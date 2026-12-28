--!strict

-- The one place that talks to Roblox's own analytics (AnalyticsService), so every event the game sends is listed here
-- (the plan is in docs/codex/DECISIONS.md, 20 Dec 2026). Roblox only takes events from the servers of a published game:
-- in Studio each event is written to the Output window instead, so a test can see what would have been sent. A call
-- that fails is logged and never stops the game.
local AnalyticsService = game:GetService("AnalyticsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Log = require(ReplicatedStorage.Shared.Log)

export type Currency = "Coins" | "XP"

local Analytics = {}

-- The journey funnel, once for every visit of every player: from joining, to being able to play, to their first and
-- second fight. What players may skip (the tutorial, the lobby games, the shop) is no step here: Roblox would count a
-- skipped step as done. It has its own events. (It replaced the onboarding funnel of 20 Dec 2026, which counted only a
-- player's very first steps; the two cannot be compared.)
Analytics.JourneyStep = {
	Joined = 1,
	Playable = 2,
	FirstFight = 3,
	FirstMatchEnded = 4,
	SecondFight = 5,
	SecondMatchEnded = 6,
}
local JOURNEY_FUNNEL = "SessionJourneyV2"
local JOURNEY_NAMES =
	{ "Joined", "Playable", "First Fight GO", "First Match Ended", "Second Fight GO", "Second Match Ended" }

-- The match funnel, once for every fighter in every match: in the match, took part (walked or punched), and still in the
-- game at the end, having taken part.
Analytics.MatchStep = {
	Started = 1,
	TookPart = 2,
	Finished = 3,
}
local MATCH_FUNNEL = "Match"
local MATCH_NAMES = { "Match Started", "Took Part", "Match Finished" }

-- The Battle Pass funnel, once for every player in every season: each tier they reach is a step (tier 5 is step 5),
-- so the dashboard shows how far players get in a season and where they stop.
local PASS_FUNNEL = "BattlePass"

local IN_STUDIO = RunService:IsStudio()
local FIELD_KEYS = {
	Enum.AnalyticsCustomFieldKeys.CustomField01.Name,
	Enum.AnalyticsCustomFieldKeys.CustomField02.Name,
	Enum.AnalyticsCustomFieldKeys.CustomField03.Name,
}

local function send(what: string, call: () -> ())
	if IN_STUDIO then
		Log.debug("Analytics", what)
		return
	end
	local problem = ""
	local ok = xpcall(call, function(message: any)
		problem = tostring(message)
	end)
	if not ok then
		Log.warn("Analytics", `Could not send {what}: {problem}`)
	end
end

-- Up to three "Name - Value" words to break an event down by, as Roblox's custom fields.
local function fieldsOf(fields: { string }?): { [string]: string }?
	if fields == nil or #fields == 0 then
		return nil
	end
	local named: { [string]: string } = {}
	for index, value in fields do
		local key = FIELD_KEYS[index]
		if key ~= nil then
			named[key] = value
		end
	end
	return named
end

local function economy(
	player: Player,
	flow: Enum.AnalyticsEconomyFlowType,
	currency: Currency,
	amount: number,
	balance: number,
	kind: Enum.AnalyticsEconomyTransactionType,
	sku: string
)
	if amount <= 0 then
		return
	end
	local verb = if flow == Enum.AnalyticsEconomyFlowType.Source then "earned" else "spent"
	send(`{player.Name} {verb} {amount} {currency} ({kind.Name}, {sku}), now {balance}`, function()
		AnalyticsService:LogEconomyEvent(player, flow, currency, amount, balance, kind.Name, sku)
	end)
end

-- The player earned coins or XP. `balance` is what they have after it, and `sku` says what for.
function Analytics.earned(
	player: Player,
	currency: Currency,
	amount: number,
	balance: number,
	kind: Enum.AnalyticsEconomyTransactionType,
	sku: string
)
	economy(player, Enum.AnalyticsEconomyFlowType.Source, currency, amount, balance, kind, sku)
end

-- The player spent coins. `balance` is what they have after it, and `sku` says on what (an item's id).
function Analytics.spent(
	player: Player,
	currency: Currency,
	amount: number,
	balance: number,
	kind: Enum.AnalyticsEconomyTransactionType,
	sku: string
)
	economy(player, Enum.AnalyticsEconomyFlowType.Sink, currency, amount, balance, kind, sku)
end

-- The player reached a step of the journey funnel (see `Analytics.JourneyStep`) in the visit `sessionId`.
function Analytics.journeyStep(player: Player, sessionId: string, step: number)
	local name = JOURNEY_NAMES[step]
	if name == nil then
		return
	end
	send(`{player.Name} journey step {step}: {name}`, function()
		AnalyticsService:LogFunnelStepEvent(player, JOURNEY_FUNNEL, sessionId, step, name)
	end)
end

-- The player reached a step of the match funnel (see `Analytics.MatchStep`) in the match `matchId`.
function Analytics.matchStep(player: Player, matchId: string, step: number)
	local name = MATCH_NAMES[step]
	if name == nil then
		return
	end
	send(`{player.Name} match step {step}: {name}`, function()
		AnalyticsService:LogFunnelStepEvent(player, MATCH_FUNNEL, matchId, step, name)
	end)
end

-- The player reached a tier of a season's Battle Pass.
function Analytics.passTier(player: Player, season: number, tier: number)
	send(`{player.Name} Battle Pass season {season} tier {tier}`, function()
		AnalyticsService:LogFunnelStepEvent(player, PASS_FUNNEL, `Season {season}`, tier, `Tier {tier}`)
	end)
end

-- A number about the player's game, under a name of its own, with up to three "Name - Value" words to break it down by.
function Analytics.custom(player: Player, name: string, value: number, fields: { string }?)
	local words = if fields ~= nil and #fields > 0 then ` ({table.concat(fields, ", ")})` else ""
	send(`{player.Name} {name} = {value}{words}`, function()
		AnalyticsService:LogCustomEvent(player, name, value, fieldsOf(fields))
	end)
end

return Analytics
