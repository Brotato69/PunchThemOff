--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(script.Parent.Parent.Config)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local Quests = require(script.Parent.Quests)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

-- The ids of quests, in order.
local function ids(list: { Config.Quest }): { string }
	local found: { string } = {}
	for _, quest in list do
		table.insert(found, quest.id)
	end
	return found
end

-- What one match counts for.
local function counts(knockOffs: number, won: boolean?): Quests.Counts
	return { played = 1, knockOffs = knockOffs, wins = if won then 1 else 0 }
end

describe("Quests", function()
	it("has the design's three daily and three weekly quests, each with its own id", function()
		local function row(quest: Config.Quest): string
			return `{quest.stat} {quest.goal}: {quest.coins} coins, {quest.xp} XP`
		end
		local daily: { string } = {}
		for _, quest in Config.quests.daily do
			table.insert(daily, row(quest))
		end
		local weekly: { string } = {}
		for _, quest in Config.quests.weekly do
			table.insert(weekly, row(quest))
		end
		expect(daily).toEqual({
			"played 3: 30 coins, 10 XP",
			"knockOffs 5: 50 coins, 15 XP",
			"wins 1: 75 coins, 25 XP",
		})
		expect(weekly).toEqual({
			"played 25: 300 coins, 60 XP",
			"knockOffs 40: 400 coins, 80 XP",
			"wins 5: 500 coins, 100 XP",
		})
		local seen: { [string]: boolean } = {}
		for _, id in table.move(ids(Config.quests.daily), 1, 3, 4, ids(Config.quests.weekly)) do
			expect(seen[id]).toBeNil()
			seen[id] = true
		end
	end)

	it("adds about 3,500 XP over a 6-week season when every quest is done", function()
		local daily, weekly = 0, 0
		for _, quest in Config.quests.daily do
			daily += quest.xp
		end
		for _, quest in Config.quests.weekly do
			weekly += quest.xp
		end
		local season = daily * 7 * Config.pass.seasonWeeks + weekly * Config.pass.seasonWeeks
		expect(season).toBe(3540)
	end)

	it("counts a match for every quest, and finishes each once at its goal", function()
		local quests = Quests.new(20807, 2971)
		expect(ids(Quests.record(quests, counts(2)).quests)).toEqual({})
		expect(ids(Quests.record(quests, counts(4, true)).quests)).toEqual({ "daily_ko", "daily_win" })
		expect(quests.progress).toEqual({
			daily_play = 2,
			daily_ko = 5,
			daily_win = 1,
			weekly_play = 2,
			weekly_ko = 6,
			weekly_win = 1,
		})
		expect(ids(Quests.record(quests, counts(9, true)).quests)).toEqual({ "daily_play" })
		expect(Quests.isDone(quests, Config.quests.daily[1])).toBe(true)
		expect(Quests.progressOf(quests, Config.quests.daily[2])).toBe(5)
		expect(quests.progress.weekly_ko).toBe(15)
	end)

	it("gives a box and counts a set when every weekly quest is done, once a week", function()
		local quests = Quests.new(20807, 2971)
		quests.progress.weekly_play = 24
		quests.progress.weekly_ko = 39
		quests.progress.weekly_win = 4
		local finished = Quests.record(quests, counts(1, true))
		expect(ids(finished.quests)).toEqual({ "daily_win", "weekly_play", "weekly_ko", "weekly_win" })
		expect(finished.set).toBe(true)
		expect(quests.setDone).toBe(true)
		expect(quests.sets).toBe(1)
		expect(quests.boxes).toBe(1)
		expect(Quests.record(quests, counts(1, true)).set).toBe(false)
		expect(quests.boxes).toBe(1)
	end)

	it("starts the daily quests again every day and the weekly ones every week, keeping sets and boxes", function()
		local quests = Quests.new(20807, 2971)
		quests.progress.daily_ko = 4
		quests.done.daily_win = true
		quests.progress.weekly_ko = 30
		quests.setDone = true
		quests.sets = 3
		quests.boxes = 2
		expect(Quests.refresh(quests, 20807, 2971)).toBe(false)
		-- Monday: a new day and a new week.
		expect(Quests.refresh(quests, 20808, 2972)).toBe(true)
		expect(quests.progress).toEqual({})
		expect(quests.done).toEqual({})
		expect(quests.setDone).toBe(false)
		expect(quests.sets).toBe(3)
		expect(quests.boxes).toBe(2)
		-- Tuesday: only the daily quests start again.
		quests.progress.daily_ko = 1
		quests.progress.weekly_ko = 1
		expect(Quests.refresh(quests, 20809, 2972)).toBe(true)
		expect(quests.progress).toEqual({ weekly_ko = 1 })
	end)

	it("repairs missing and damaged quest data, and drops quests that no longer exist", function()
		expect(Quests.repair(nil)).toEqual(Quests.new(0, 0))
		expect(Quests.repair({
			day = 20807,
			week = 2971.5,
			progress = { daily_ko = 3.5, gone = 4, weekly_win = -1 },
			done = { daily_win = true, gone = true, weekly_ko = "yes" },
			setDone = 1,
			sets = 2,
			boxes = 0 / 0,
		})).toEqual({
			day = 20807,
			week = 2971,
			progress = { daily_ko = 3 },
			done = { daily_win = true },
			setDone = false,
			sets = 2,
			boxes = 0,
		})
	end)

	it("gives the screen a copy", function()
		local quests = Quests.new(20807, 2971)
		quests.progress.daily_ko = 1
		local copy = Quests.copy(quests)
		quests.progress.daily_ko = 2
		quests.done.daily_ko = true
		expect(copy.progress.daily_ko).toBe(1)
		expect(copy.done.daily_ko).toBeNil()
	end)

	it("shows the quests of a new day or week without changing the saved ones", function()
		local quests = Quests.new(100, 10)
		Quests.record(quests, counts(1))
		local sameDay = Quests.current(quests, 100, 10)
		expect(sameDay.progress.daily_ko).toBe(1)
		expect(sameDay.progress.weekly_ko).toBe(1)
		local nextDay = Quests.current(quests, 101, 10)
		expect(nextDay.progress.daily_ko).toBeNil()
		expect(nextDay.progress.weekly_ko).toBe(1)
		local nextWeek = Quests.current(quests, 107, 11)
		expect(nextWeek.progress.weekly_ko).toBeNil()
		expect(quests.day).toBe(100)
		expect(quests.progress.daily_ko).toBe(1)
	end)

	it("finds a quest and its kind by id", function()
		expect((Quests.find("weekly_win") :: Config.Quest).goal).toBe(5)
		expect(Quests.find("nothing")).toBeNil()
		expect(Quests.kindOf("daily_play")).toBe("Daily")
		expect(Quests.kindOf("weekly_play")).toBe("Weekly")
		expect(Quests.kindOf("nothing")).toBeNil()
	end)
end)
