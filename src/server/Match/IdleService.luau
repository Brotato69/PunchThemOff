--!strict

-- Switches players who do nothing in matches to AFK (adapted from Bombastic). A fighter who neither walks nor punches in
-- a few matches in a row sits out the next ones instead of keeping matches going without playing, and is told so. The
-- match payout asks it who took part. IdleWatch holds the rules; this gathers positions, hits and punches and carries
-- out the decision.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local IdleWatch = require(ReplicatedStorage.Shared.Game.IdleWatch)
local KnockRules = require(ReplicatedStorage.Shared.Game.KnockRules)
local Log = require(ReplicatedStorage.Shared.Log)
local MatchMachine = require(ReplicatedStorage.Shared.Game.MatchMachine)
local Net = require(ReplicatedStorage.Shared.Net)
local Phase = require(ReplicatedStorage.Shared.Game.Phase)
local Safely = require(ReplicatedStorage.Shared.Safely)
local Fighters = require(script.Parent.Fighters)
local MatchListener = require(script.Parent.MatchListener)

export type Dependencies = {
	fighters: Fighters.Fighters,
	-- Switches a player to AFK.
	setAfk: (userId: number, afk: boolean) -> (),
}

export type IdleService = MatchListener.Listener & {
	-- A fighter punched, which counts as playing.
	punched: (userId: number) -> (),
	-- A fighter was hit: being thrown does not count as walking.
	pushed: (userId: number) -> (),
	-- Whether a fighter walked or punched during the fight of the current match (or the one that just ended).
	tookPart: (userId: number) -> boolean,
	stop: () -> (),
}

local IdleService = {}

function IdleService.start(deps: Dependencies): IdleService
	local watch = IdleWatch.new(Config.idle)
	local current = MatchMachine.new()

	-- A failing look is logged and the next one still happens, so the watching never stops for good.
	local loop = Safely.loop("Idle", Config.idle.checkSeconds, function()
		if current.phase ~= Phase.Fight then
			return
		end
		local now = os.clock()
		for _, userId in current.alive do
			local character = deps.fighters.characterOf(userId)
			local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
			if character == nil or root == nil or not root:IsA("BasePart") then
				continue
			end
			if character:GetAttribute(KnockRules.DOWN_ATTRIBUTE) == true then
				-- Flying or lying down after a hit: measuring starts again once they are back up.
				watch.pushed(userId)
			else
				watch.observe(userId, root.Position, now)
			end
		end
	end)

	local leaving = Players.PlayerRemoving:Connect(function(player: Player)
		watch.forget(player.UserId)
	end)

	local function onStateChanged(state: MatchMachine.State, previous: MatchMachine.State)
		current = state
		if state.phase == previous.phase then
			return
		end

		if state.phase == Phase.Intro then
			-- Only real players: a test fighter never plays.
			local players: { number } = {}
			for _, userId in state.fighters do
				if not deps.fighters.isTestFighter(userId) then
					table.insert(players, userId)
				end
			end
			watch.matchStarted(players)
		elseif state.phase == Phase.Fight then
			watch.fightStarted(os.clock())
		elseif state.phase == Phase.Winner then
			for _, userId in watch.matchEnded() do
				Log.info(
					"Idle",
					`Player {userId} did nothing in {Config.idle.matchesToAfk} matches in a row, so is AFK`
				)
				deps.setAfk(userId, true)
				local player = Players:GetPlayerByUserId(userId)
				if player ~= nil then
					Net.afkNotice:fire(player)
				end
			end
		end
	end

	return {
		onStateChanged = onStateChanged,
		punched = watch.punched,
		pushed = watch.pushed,
		tookPart = watch.tookPart,
		stop = function()
			task.cancel(loop)
			leaving:Disconnect()
		end,
	}
end

return IdleService
