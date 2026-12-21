--!strict

-- The quest rules (stage 9). Three daily quests start again at 00:00 UTC and three weekly quests every Monday at
-- 00:00 UTC (Config.quests). Every finished match the player took part in counts for them: one match played, the
-- players they knocked off, and a win. A quest pays its coins and XP once, the moment it is done; finishing every
-- weekly quest also gives a box (once a week) and counts towards the quest-set titles. A missed day costs nothing, and
-- there are no streaks. It works on the "quests" part of a player's saved data, so every rule can be tested.
local Config = require(script.Parent.Parent.Config)

export type Kind = "Daily" | "Weekly"

-- The quests part of a player's saved data.
export type QuestData = {
	-- The day (Calendar.dayOf) the daily quests' progress is for, and the week (Calendar.weekOf) of the weekly ones.
	day: number,
	week: number,
	-- How far the player is with each quest of that day and week, and which ones they finished (by quest id).
	progress: { [string]: number },
	done: { [string]: boolean },
	-- Whether they finished every weekly quest of that week (which gave a box).
	setDone: boolean,
	-- How many weekly sets they ever finished (for titles), and how many boxes they have not opened yet.
	sets: number,
	boxes: number,
}

-- What a finished match counts for every quest: matches played (1), players knocked off, and wins (1 or 0).
export type Counts = {
	played: number,
	knockOffs: number,
	wins: number,
}

-- What a match finished: the quests that are done now (daily ones first), and whether it finished the weekly set.
export type Finished = {
	quests: { Config.Quest },
	set: boolean,
}

local Quests = {}

-- Every quest by its id, and whether it is a daily or a weekly one.
local function byId(): { [string]: Kind }
	local kinds: { [string]: Kind } = {}
	for _, quest in Config.quests.daily do
		kinds[quest.id] = "Daily"
	end
	for _, quest in Config.quests.weekly do
		kinds[quest.id] = "Weekly"
	end
	return kinds
end

function Quests.new(day: number, week: number): QuestData
	return { day = day, week = week, progress = {}, done = {}, setDone = false, sets = 0, boxes = 0 }
end

local function whole(value: unknown): number
	if typeof(value) ~= "number" or value ~= value or value == math.huge or value < 0 then
		return 0
	end
	return math.floor(value)
end

-- Makes loaded quest data safe to use: anything missing or of the wrong kind starts again, every number is a whole
-- number, and progress on quests that no longer exist is dropped.
function Quests.repair(raw: unknown): QuestData
	if typeof(raw) ~= "table" then
		return Quests.new(0, 0)
	end
	local given = raw :: any
	local quests = Quests.new(whole(given.day), whole(given.week))
	local known = byId()
	if typeof(given.progress) == "table" then
		for id, count in given.progress do
			if typeof(id) == "string" and known[id] ~= nil and whole(count) > 0 then
				quests.progress[id] = whole(count)
			end
		end
	end
	if typeof(given.done) == "table" then
		for id, value in given.done do
			if typeof(id) == "string" and known[id] ~= nil and value == true then
				quests.done[id] = true
			end
		end
	end
	quests.setDone = given.setDone == true
	quests.sets = whole(given.sets)
	quests.boxes = whole(given.boxes)
	return quests
end

-- A copy for the player's screen: the server changes its own in place, and the copy shows what changed.
function Quests.copy(quests: QuestData): QuestData
	local copy = table.clone(quests)
	copy.progress = table.clone(quests.progress)
	copy.done = table.clone(quests.done)
	return copy
end

local function clear(quests: QuestData, list: { Config.Quest })
	for _, quest in list do
		quests.progress[quest.id] = nil
		quests.done[quest.id] = nil
	end
end

-- Starts the new day's daily quests if `day` is not the one the data is for, and the new week's weekly quests if `week`
-- is not. Returns whether it did either.
function Quests.refresh(quests: QuestData, day: number, week: number): boolean
	local changed = false
	if quests.day ~= day then
		clear(quests, Config.quests.daily)
		quests.day = day
		changed = true
	end
	if quests.week ~= week then
		clear(quests, Config.quests.weekly)
		quests.week = week
		quests.setDone = false
		changed = true
	end
	return changed
end

-- The quests as they stand on `day` and in `week`: a copy, started again for a new day or week. For the screen, which
-- can see a new day start before the server has updated the data. It never changes `quests`.
function Quests.current(quests: QuestData, day: number, week: number): QuestData
	local copy = Quests.copy(quests)
	Quests.refresh(copy, day, week)
	return copy
end

-- How far the player is with a quest (never more than its goal).
function Quests.progressOf(quests: QuestData, quest: Config.Quest): number
	return math.min(quests.progress[quest.id] or 0, quest.goal)
end

-- Whether the player finished a quest (in the day or week the data is for).
function Quests.isDone(quests: QuestData, quest: Config.Quest): boolean
	return quests.done[quest.id] == true
end

-- Counts a finished match for every quest that is not done yet. Returns the quests it finished, and whether that
-- finished the weekly set (which gives a box and counts towards the quest-set titles). Paying their coins and XP is
-- up to the caller.
function Quests.record(quests: QuestData, counts: Counts): Finished
	local finished: Finished = { quests = {}, set = false }
	local function count(list: { Config.Quest })
		for _, quest in list do
			if quests.done[quest.id] then
				continue
			end
			local stat = quest.stat
			local amount = whole(
				if stat == "played" then counts.played elseif stat == "knockOffs" then counts.knockOffs else counts.wins
			)
			local progress = math.min(quest.goal, (quests.progress[quest.id] or 0) + amount)
			if progress > 0 then
				quests.progress[quest.id] = progress
			end
			if progress >= quest.goal then
				quests.done[quest.id] = true
				table.insert(finished.quests, quest)
			end
		end
	end
	count(Config.quests.daily)
	count(Config.quests.weekly)

	if not quests.setDone and #Config.quests.weekly > 0 then
		for _, quest in Config.quests.weekly do
			if not quests.done[quest.id] then
				return finished
			end
		end
		quests.setDone = true
		quests.sets += 1
		quests.boxes += 1
		finished.set = true
	end
	return finished
end

-- A quest by its id, or nil if there is none.
function Quests.find(id: string): Config.Quest?
	for _, quest in Config.quests.daily do
		if quest.id == id then
			return quest
		end
	end
	for _, quest in Config.quests.weekly do
		if quest.id == id then
			return quest
		end
	end
	return nil
end

-- Whether a quest is a daily or a weekly one, or nil if there is no such quest.
function Quests.kindOf(id: string): Kind?
	return byId()[id]
end

return Quests
