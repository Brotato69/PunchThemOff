--!strict

-- Knocked-out fighters choose: watch the rest of the fight (what happens by itself), or go back to the lobby and play
-- there until the next match (their screen asks with Net.backToLobby). Those who went back stay where they are when the
-- match ends, instead of being put back on the lobby pad in the middle of what they are doing.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Phase = require(ReplicatedStorage.Shared.Game.Phase)
local MatchListener = require(script.Parent.MatchListener)

export type Options = {
	-- Whether this player was knocked out of the running match (and the match is not over yet).
	isOut: (userId: number) -> boolean,
	-- Takes the player back to the lobby with a fresh character.
	goBack: (player: Player) -> (),
}

export type BackToLobby = {
	-- Whether this player is out of the running match and watching it, so they get no character until it ends.
	keepsWatching: (userId: number) -> boolean,
	-- Whether this player went back to the lobby during the match and is there now, with a living character.
	isBackInLobby: (player: Player) -> boolean,
	-- Forgets who went back once a new match starts.
	listener: MatchListener.Listener,
	stop: () -> (),
}

local BackToLobby = {}

local function hasLivingCharacter(player: Player): boolean
	local character = player.Character
	local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
	return humanoid ~= nil and humanoid.Health > 0
end

function BackToLobby.start(options: Options): BackToLobby
	-- Who went back during the running match.
	local wentBack: { [number]: boolean } = {}

	local stopListening = Net.backToLobby:connect(function(player: Player)
		local userId = player.UserId
		-- Once per match, and only for a player who really is out (asking at any other time does nothing).
		if wentBack[userId] or not options.isOut(userId) or player.Parent ~= Players then
			return
		end
		wentBack[userId] = true
		options.goBack(player)
	end)

	return {
		keepsWatching = function(userId: number): boolean
			return options.isOut(userId) and not wentBack[userId]
		end,
		isBackInLobby = function(player: Player): boolean
			return wentBack[player.UserId] == true and hasLivingCharacter(player)
		end,
		listener = {
			onStateChanged = function(state, previous)
				if state.phase == Phase.Intro and previous.phase ~= Phase.Intro then
					table.clear(wentBack)
				end
			end,
		},
		stop = function()
			stopListening()
		end,
	}
end

return BackToLobby
