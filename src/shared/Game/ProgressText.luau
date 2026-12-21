--!strict

-- The words players read in the Battle Pass and Quests windows (stage 9): how far they are, when something new starts,
-- the box odds, and the answers after asking to open a box. One place, so the wording is easy to change.
local Boxes = require(script.Parent.Boxes)
local Catalogue = require(script.Parent.Catalogue)
local HudText = require(script.Parent.HudText)

local ProgressText = {}

-- What the server answers when a screen asks to open a box (anything but "Opened").
local openMessages: { [string]: string } = {
	NoBox = "No box to open yet: finish every weekly quest to earn one",
	InMatch = "Boxes cannot be opened during a match",
	TooFast = "Slow down a little",
	NotReady = "Your data is still loading, try again in a moment",
}

-- A share in percent, as the odds show it: "60%", or "2.5%" when it is not a whole number.
function ProgressText.percent(value: number): string
	local tenths = math.floor(value * 10 + 0.5)
	if tenths % 10 == 0 then
		return `{tenths // 10}%`
	end
	return `{tenths / 10}%`
end

-- The box odds, shown before opening one: "Common 60%   Rare 28%   Epic 10%   Legendary 2%".
function ProgressText.odds(): string
	local parts: { string } = {}
	for _, chance in Boxes.chances() do
		table.insert(parts, `{chance.rarity} {ProgressText.percent(chance.percent)}`)
	end
	return table.concat(parts, "   ")
end

-- What the screen says after asking to open a box, when nothing was opened.
function ProgressText.afterOpen(result: string): string
	return openMessages[result] or "Something went wrong, please try again"
end

-- What was in a box, as its reveal says it: the item's name and rarity, and whether it is new.
function ProgressText.opened(id: string, coins: number): (string, string)
	local item = Catalogue.item(id)
	local name = if item ~= nil then item.name else id
	if coins > 0 then
		return name, `Already yours: +{HudText.number(coins)} coins`
	end
	return name, "New in your Locker"
end

-- "2/5", never more than the goal.
function ProgressText.progress(have: number, goal: number): string
	return `{HudText.number(math.min(have, goal))}/{HudText.number(goal)}`
end

-- When the quests of a kind start again: "New in 5h 3m".
function ProgressText.newIn(secondsLeft: number): string
	return `New in {HudText.timeLeft(secondsLeft)}`
end

-- The weekly box's line under its name: how many weekly quests are done, or that this week's box was earned.
function ProgressText.boxStatus(done: number, total: number, setDone: boolean): string
	if setDone then
		return "This week's box is yours!"
	end
	return `Finish every weekly quest: {done}/{total}`
end

-- The Open button's words: "Open (2)", or "No box" while there is none.
function ProgressText.openButton(boxes: number): string
	return if boxes > 0 then `Open ({boxes})` else "No box"
end

-- The line under the season's name: when it ends.
function ProgressText.seasonEnds(secondsLeft: number): string
	return `Ends in {HudText.timeLeft(secondsLeft)}`
end

-- The XP line of the pass: "185 / 350 XP to tier 6", or that the season is complete.
function ProgressText.tierXp(into: number, needed: number, tier: number, tiers: number): string
	if tier >= tiers then
		return "Season complete!"
	end
	return `{HudText.number(into)} / {HudText.number(needed)} XP to tier {tier + 1}`
end

-- What a tier's reward is, said when the player presses it: "Tier 15 Premium: Lava Fist (Legendary)" or
-- "Tier 3 Free: 50 coins", and whether it is theirs, or what it takes: the premium pass, or the XP still to earn.
function ProgressText.reward(
	track: "Free" | "Premium",
	tier: number,
	item: string?,
	coins: number,
	given: boolean,
	premium: boolean,
	xpToGo: number
): string
	local known = if item ~= nil then Catalogue.item(item) else nil
	local what = if known ~= nil then `{known.name} ({known.rarity})` else `{HudText.number(coins)} coins`
	local words = `Tier {tier} {track}: {what}`
	if given then
		return `{words}, yours`
	elseif track == "Premium" and not premium then
		return `{words}, with the premium pass`
	end
	return `{words}, {HudText.number(xpToGo)} XP to go`
end

return ProgressText
