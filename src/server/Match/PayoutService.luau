--!strict

-- Pays every fighter for a match: coins and XP for what they did (see Payout), counted in their saved data together
-- with the match itself (played, won, knock-offs), and shown on their screen as a pop-up once they are back in the
-- lobby. The match also moves their quests and Battle Pass on; what that gives them comes as pop-ups too (see
-- RewardNotes). Each fighter is paid once: when the match ends, or, for a fighter who leaves the game before that, as
-- they leave. A leaver counts as out at that moment and is paid at the place that gives them. Test fighters are never
-- paid.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Log = require(ReplicatedStorage.Shared.Log)
local MatchMachine = require(ReplicatedStorage.Shared.Game.MatchMachine)
local Net = require(ReplicatedStorage.Shared.Net)
local Payout = require(ReplicatedStorage.Shared.Game.Payout)
local Phase = require(ReplicatedStorage.Shared.Game.Phase)
local PlayerProfile = require(ReplicatedStorage.Shared.Game.PlayerProfile)
local RewardNotes = require(ReplicatedStorage.Shared.Game.RewardNotes)
local PlayerDataApi = require(script.Parent.Parent.Data.PlayerDataApi)
local Fighters = require(script.Parent.Fighters)
local MatchListener = require(script.Parent.MatchListener)

type State = MatchMachine.State

-- What the analytics are told about a fighter's payout.
export type Report = {
	payout: Payout.Payout,
	-- What the player has after it (coins, XP and matches played).
	totals: PlayerProfile.Totals,
	tookPart: boolean,
	knockOffs: number,
	-- Whether they were still in the game when the match ended. For a player who left before that: whether they were
	-- still in the fight when they left, and how long after "GO!" they left (0 during the 3-2-1), in seconds.
	stayed: boolean,
	leftWhileAlive: boolean,
	leftAfterSeconds: number,
}

export type Dependencies = {
	data: PlayerDataApi.PlayerData,
	fighters: Fighters.Fighters,
	-- Whether a fighter walked or punched during the fight (IdleService).
	tookPart: (userId: number) -> boolean,
	-- Whether a player has a friend in this server (FriendBonusService).
	hasFriend: (player: Player) -> boolean,
	-- Told about every payout, for the analytics.
	report: (player: Player, report: Report) -> (),
}

export type PayoutService = MatchListener.Listener & {
	-- A player is leaving the game. If they are in the running match and not paid yet, they are paid now (PlayerData
	-- calls this just before their data is put away).
	leaving: (player: Player) -> (),
}

local PayoutService = {}

-- The moment the match was decided: when the last player went out (or left).
local function decidedAt(state: State): number
	local last: number? = nil
	for _, removal in state.removed do
		last = math.max(last or removal.at, removal.at)
	end
	return last or os.clock()
end

local function removalOf(state: State, userId: number): MatchMachine.Removal?
	for _, removal in state.removed do
		if removal.userId == userId then
			return removal
		end
	end
	return nil
end

local function knockOffsBy(state: State, userId: number): number
	local count = 0
	for _, removal in state.removed do
		if removal.by == userId then
			count += 1
		end
	end
	return count
end

function PayoutService.new(deps: Dependencies): PayoutService
	-- The match as it was last seen, when the fight started (os.clock()), and who has been paid for it.
	local latest = MatchMachine.new()
	local fightStartedAt: number? = nil
	local paid: { [number]: boolean } = {}

	-- Pays one fighter for the match as it stands in `state`. `endedAt` is when the match was decided, or now for a
	-- player who is leaving it.
	local function pay(player: Player, state: State, endedAt: number, stayed: boolean)
		local userId = player.UserId
		if paid[userId] then
			return
		end
		-- Marked first, so nothing that goes wrong below can ever pay them twice.
		paid[userId] = true

		local place, drew = MatchMachine.placeOf(state, userId)
		local at = PlayerProfile.momentOf(os.time())
		local bonuses = deps.data.matchBonuses(player, at.day)
		if place == nil or bonuses == nil then
			return
		end

		local removal = removalOf(state, userId)
		local startedAt = fightStartedAt
		local outAt = if removal ~= nil then removal.at else endedAt
		local secondsAlive = if startedAt ~= nil then math.max(0, outAt - startedAt) else 0
		local knockOffs = knockOffsBy(state, userId)
		local tookPart = deps.tookPart(userId)
		local payout = Payout.build({
			tookPart = tookPart,
			secondsAlive = secondsAlive,
			knockOffs = knockOffs,
			place = place,
			drew = drew,
			firstMatch = bonuses.firstMatch,
			firstOfDay = bonuses.firstOfDay,
			friend = deps.hasFriend(player),
			boost = deps.data.boostFactor(player),
		}, Config.rewards)

		local totals = deps.data.recordMatch(player, {
			won = state.winner == userId,
			knockOffs = knockOffs,
			coins = payout.coins,
			xp = payout.xp,
			tookPart = tookPart,
			at = at,
		})
		if totals == nil then
			return
		end
		if stayed then
			Net.payout:fire(player, payout)
			local notes = RewardNotes.fromGains(totals.gains, totals.boxes)
			if #notes > 0 then
				Net.rewards:fire(player, notes)
			end
		end
		local details = {
			if drew then `{Payout.ordinal(place)}, draw` else Payout.ordinal(place),
			`{math.floor(secondsAlive)} s alive`,
			if knockOffs == 1 then "1 knock-off" else `{knockOffs} knock-offs`,
		}
		if not stayed then
			table.insert(details, "left")
		end
		Log.info(
			"Payout",
			`{player.Name} earned {payout.coins} coins and {payout.xp} XP ({table.concat(details, ", ")})`
		)

		local stillIn = table.find(state.alive, userId) ~= nil or (removal ~= nil and removal.reason == "Left")
		deps.report(player, {
			payout = payout,
			totals = totals,
			tookPart = tookPart,
			knockOffs = knockOffs,
			stayed = stayed,
			leftWhileAlive = not stayed and stillIn,
			leftAfterSeconds = if not stayed and startedAt ~= nil then math.max(0, os.clock() - startedAt) else 0,
		})
	end

	local function onStateChanged(state: State, previous: State)
		latest = state
		if state.phase == previous.phase then
			return
		end
		if state.phase == Phase.Intro then
			table.clear(paid)
			fightStartedAt = nil
		elseif state.phase == Phase.Fight then
			fightStartedAt = os.clock()
		elseif state.phase == Phase.Winner then
			local endedAt = decidedAt(state)
			for _, userId in state.fighters do
				local player = Players:GetPlayerByUserId(userId)
				if player ~= nil and not deps.fighters.isTestFighter(userId) then
					pay(player, state, endedAt, true)
				end
			end
		end
	end

	local function leaving(player: Player)
		local state = latest
		if Phase.isMatchPhase(state.phase) and table.find(state.fighters, player.UserId) ~= nil then
			pay(player, state, os.clock(), false)
		end
	end

	return { onStateChanged = onStateChanged, leaving = leaving }
end

return PayoutService
