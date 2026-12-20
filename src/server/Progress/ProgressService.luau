--!strict

-- The Battle Pass, the quests and the boxes on the server (stage 9). Their rewards are given by the server the moment
-- they are earned (see PlayerData.recordMatch), with nothing to claim. A player's screen can only ask to open a box it
-- has, and say it looked at the Battle Pass (for its button's dot). Every request is checked against the player's saved
-- data, a screen that asks faster than any real player would is told so (the limits are in Config.boxes and
-- Config.pass), and boxes cannot be opened during a match.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Boxes = require(ReplicatedStorage.Shared.Game.Boxes)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local RateLimiter = require(ReplicatedStorage.Shared.Game.RateLimiter)
local Trove = require(ReplicatedStorage.Packages.Trove)
local PlayerDataApi = require(script.Parent.Parent.Data.PlayerDataApi)

export type Deps = {
	data: PlayerDataApi.PlayerData,
	-- Whether the player is in the running match and still standing (the 3-2-1 and the fight).
	inMatch: (userId: number) -> boolean,
	-- The player opened a box: what was in it, and their coins after it.
	onBoxOpened: (player: Player, opened: Boxes.Opened, balance: number) -> (),
}

local ProgressService = {}

local function answer(result: string): Net.BoxAnswer
	return { result = result, item = "", coins = 0 }
end

-- Starts answering requests. Returns a function that stops it.
function ProgressService.start(deps: Deps): () -> ()
	local trove = Trove.new()
	local limiter = RateLimiter.new({
		open = Config.boxes.openLimit,
		seen = Config.pass.seenLimit,
	})
	trove:Connect(Players.PlayerRemoving, function(player: Player)
		limiter.forget(player.UserId)
	end)

	Net.openBox:onRequest(function(player: Player): Net.BoxAnswer
		if not limiter.allow(player.UserId, "open", os.clock()) then
			return answer("TooFast")
		end
		if deps.inMatch(player.UserId) then
			return answer("InMatch")
		end
		local result = deps.data.openBox(player)
		if result == nil then
			return answer("NotReady")
		end
		local opened = result.opened
		if opened == nil then
			return answer("NoBox")
		end
		deps.onBoxOpened(player, opened, result.coins)
		return { result = "Opened", item = opened.item, coins = opened.coins }
	end)

	trove:Add(Net.passSeen:connect(function(player: Player)
		if limiter.allow(player.UserId, "seen", os.clock()) then
			deps.data.markPassSeen(player)
		end
	end))

	return function()
		trove:Destroy()
	end
end

return ProgressService
