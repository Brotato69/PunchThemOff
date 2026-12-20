--!strict

-- Looks after the friend bonus in this server (adapted from Bombastic): asks Roblox which of the players are friends,
-- and marks every player who has a friend here with a player attribute, which their screen shows and the match payout
-- reads. The rules are in FriendBonusCore (tested without Roblox).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local FriendBonus = require(ReplicatedStorage.Shared.Game.FriendBonus)
local Log = require(ReplicatedStorage.Shared.Log)
local Trove = require(ReplicatedStorage.Packages.Trove)
local FriendBonusCore = require(script.Parent.FriendBonusCore)

export type FriendBonusService = {
	-- Whether the player has a friend in this server right now. It reads the player's attribute, which stays as it was
	-- while the player is leaving, so a leaving player's match payout still knows.
	hasFriend: (player: Player) -> boolean,
	stop: () -> (),
}

local FriendBonusServiceModule = {}

function FriendBonusServiceModule.start(): FriendBonusService
	local settings = Config.friends
	local trove = Trove.new()

	-- Asks Roblox. Roblox can fail for a moment, so a failed question is asked again a little later. If it keeps failing
	-- the two count as not friends, which only costs them the bonus.
	local function areFriends(userId: number, otherId: number): boolean
		for attempt = 1, settings.checkAttempts do
			local player = Players:GetPlayerByUserId(userId)
			if player == nil or Players:GetPlayerByUserId(otherId) == nil then
				return false
			end

			local ok, answer = pcall(function(): boolean
				return player:IsFriendsWith(otherId)
			end)
			if ok then
				return answer
			end
			if attempt < settings.checkAttempts then
				task.wait(settings.checkRetrySeconds)
			else
				Log.warn("Friends", `Could not ask Roblox whether {userId} and {otherId} are friends: {answer}`)
			end
		end
		return false
	end

	local core = FriendBonusCore.new({
		areFriends = areFriends,
		changed = function(userId: number, hasFriend: boolean)
			local player = Players:GetPlayerByUserId(userId)
			if player ~= nil then
				player:SetAttribute(FriendBonus.ATTRIBUTE, hasFriend)
				Log.info(
					"Friends",
					`{player.Name} {if hasFriend then "has a friend here now" else "has no friend here now"}`
				)
			end
		end,
	})

	local function onPlayer(player: Player)
		player:SetAttribute(FriendBonus.ATTRIBUTE, false)
		task.spawn(core.join, player.UserId)
	end

	trove:Connect(Players.PlayerAdded, onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	trove:Connect(Players.PlayerRemoving, function(player: Player)
		core.leave(player.UserId)
	end)

	return {
		hasFriend = function(player: Player): boolean
			return player:GetAttribute(FriendBonus.ATTRIBUTE) == true
		end,
		stop = function()
			trove:Destroy()
		end,
	}
end

return FriendBonusServiceModule
