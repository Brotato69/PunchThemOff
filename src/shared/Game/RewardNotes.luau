--!strict

-- The rewards a player's screen announces in the lobby (stage 9): quests finished, the weekly set done (a box), a
-- Battle Pass tier reached and what it gave, and titles earned. The server turns what a match (or buying premium) gave
-- into these notes and sends them; the screen shows them as pop-ups once the player is back in the lobby. Rewards are
-- already the player's when the note arrives: there is nothing to claim.
local BattlePass = require(script.Parent.BattlePass)
local Catalogue = require(script.Parent.Catalogue)
local Config = require(script.Parent.Parent.Config)
local HudText = require(script.Parent.HudText)
local PlayerProfile = require(script.Parent.PlayerProfile)
local Quests = require(script.Parent.Quests)

export type Kind = "Quest" | "QuestSet" | "Tier" | "PassItem" | "PassCoins" | "Title"

export type Note = {
	kind: Kind,
	-- The quest's, item's or title's id; "" for a note about none.
	id: string,
	-- The tier (Tier, PassItem, PassCoins), or the boxes the player has now (QuestSet); 0 otherwise.
	count: number,
	-- The coins and XP that came with it (for a Battle Pass item the player already had, the coins it turned into).
	coins: number,
	xp: number,
	-- Whether it came from the premium track (PassItem, PassCoins).
	premium: boolean,
}

-- One pop-up in the lobby: its kind (for its colour and picture), its words, the item it shows (if any), and the tier
-- it is about (the last one for coins from several tiers; 0 for none).
export type Toast = {
	kind: Kind,
	headline: string,
	line: string,
	item: string?,
	tier: number,
}

local RewardNotes = {}

local function note(kind: Kind, id: string, count: number, coins: number, xp: number, premium: boolean?): Note
	return { kind = kind, id = id, count = count, coins = coins, xp = xp, premium = premium == true }
end

-- The note for reaching a Battle Pass tier.
function RewardNotes.tierReached(tier: number): Note
	return note("Tier", "", tier, 0, 0)
end

-- The notes for Battle Pass rewards given (a tier's item, or coins).
function RewardNotes.fromPass(given: { BattlePass.Given }): { Note }
	local notes: { Note } = {}
	for _, reward in given do
		local premium = reward.track == "Premium"
		if reward.item ~= nil then
			table.insert(notes, note("PassItem", reward.item, reward.tier, reward.coins, 0, premium))
		elseif reward.coins > 0 then
			table.insert(notes, note("PassCoins", "", reward.tier, reward.coins, 0, premium))
		end
	end
	return notes
end

-- The notes for what a match gave on top of its payout. `boxes` is how many boxes the player has after it.
function RewardNotes.fromGains(gains: PlayerProfile.Gains, boxes: number): { Note }
	local notes: { Note } = {}
	for _, id in gains.quests do
		local quest = Quests.find(id)
		if quest ~= nil then
			table.insert(notes, note("Quest", id, 0, quest.coins, quest.xp))
		end
	end
	if gains.setDone then
		table.insert(notes, note("QuestSet", "", boxes, 0, 0))
	end
	if gains.tier > gains.tierBefore then
		table.insert(notes, RewardNotes.tierReached(gains.tier))
	end
	for _, passNote in RewardNotes.fromPass(gains.passRewards) do
		table.insert(notes, passNote)
	end
	for _, id in gains.newTitles do
		table.insert(notes, note("Title", id, 0, 0, 0))
	end
	return notes
end

-- What a quest asks for, as its row in the Quests window says it: "Play 3 matches", "Win a match", ...
function RewardNotes.questText(quest: Config.Quest): string
	local goal = quest.goal
	if quest.stat == "played" then
		return if goal == 1 then "Play a match" else `Play {HudText.number(goal)} matches`
	elseif quest.stat == "knockOffs" then
		return if goal == 1 then "Knock off a player" else `Knock off {HudText.number(goal)} players`
	end
	return if goal == 1 then "Win a match" else `Win {HudText.number(goal)} matches`
end

-- "+50 coins", "+15 XP", "+50 coins  +15 XP", or "" for nothing.
function RewardNotes.amounts(coins: number, xp: number): string
	local parts: { string } = {}
	if coins > 0 then
		table.insert(parts, `+{HudText.number(coins)} coins`)
	end
	if xp > 0 then
		table.insert(parts, `+{HudText.number(xp)} XP`)
	end
	return table.concat(parts, "  ")
end

-- The words of a note's pop-up: a headline and a line under it.
function RewardNotes.text(entry: Note): (string, string)
	local kind = entry.kind
	if kind == "Quest" then
		local quest = Quests.find(entry.id)
		local what = if quest ~= nil then RewardNotes.questText(quest) else "Quest"
		return "Quest done!", `{what}   {RewardNotes.amounts(entry.coins, entry.xp)}`
	elseif kind == "QuestSet" then
		return "Weekly quests done!", "You earned a box: open it in Quests"
	elseif kind == "Tier" then
		return `Battle Pass tier {entry.count}!`, "Your rewards are in the Locker"
	elseif kind == "PassItem" then
		local item = Catalogue.item(entry.id)
		local name = if item ~= nil then item.name else entry.id
		local track = if entry.premium then "Premium" else "Free"
		local headline = `Tier {entry.count} {track}: {name}`
		if entry.coins > 0 then
			return headline, `You already had it: {RewardNotes.amounts(entry.coins, 0)}`
		end
		return headline, "New in your Locker"
	elseif kind == "PassCoins" then
		local track = if entry.premium then "Premium" else "Free"
		return `Tier {entry.count} {track}`, RewardNotes.amounts(entry.coins, 0)
	end
	local item = Catalogue.item(entry.id)
	return "New title!", if item ~= nil then item.name else entry.id
end

-- The pop-ups for a batch of notes, in their order: one for each note, except that the coins of every coin tier come
-- together in one ("+200 coins from tiers 2 and 4"), so reaching several tiers at once does not fill the screen.
function RewardNotes.toasts(notes: { Note }): { Toast }
	local toasts: { Toast } = {}
	local coins = 0
	local coinTiers: { number } = {}
	local counted: { [number]: boolean } = {}
	local coinToast: Toast? = nil
	for _, entry in notes do
		if entry.kind == "PassCoins" then
			coins += entry.coins
			if not counted[entry.count] then
				counted[entry.count] = true
				table.insert(coinTiers, entry.count)
			end
			if coinToast == nil then
				local toast: Toast = { kind = "PassCoins", headline = "", line = "", tier = 0 }
				coinToast = toast
				table.insert(toasts, toast)
			end
			continue
		end
		local headline, line = RewardNotes.text(entry)
		local kind: Kind = entry.kind
		local item = if kind == "PassItem" or kind == "Title" then entry.id else nil
		local tier = if kind == "Tier" or kind == "PassItem" then entry.count else 0
		table.insert(toasts, { kind = kind, headline = headline, line = line, item = item, tier = tier })
	end
	if coinToast ~= nil then
		table.sort(coinTiers)
		local first, last = coinTiers[1], coinTiers[#coinTiers]
		coinToast.headline = "Battle Pass coins"
		coinToast.tier = last
		local tiers = if #coinTiers == 1
			then `tier {first}`
			elseif #coinTiers == 2 then `tiers {first} and {last}`
			else `{#coinTiers} tiers`
		coinToast.line = `{RewardNotes.amounts(coins, 0)} from {tiers}`
	end
	return toasts
end

return RewardNotes
