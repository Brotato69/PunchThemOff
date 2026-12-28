--!strict

-- Whether the player is busy with Punch-a-Pop, for the HUD: during a round, and in the short pause before the next one,
-- which starts by itself while they stay in the field (see PunchPark). Without that pause the lobby's buttons would come
-- up for three seconds between two rounds, under a thumb that is steering.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bodies = require(ReplicatedStorage.Shared.Game.Bodies)
local LobbyActivityRules = require(ReplicatedStorage.Shared.Game.LobbyActivityRules)
local ParkRules = require(ReplicatedStorage.Shared.Game.ParkRules)
local Vide = require(ReplicatedStorage.Packages.Vide)

-- How often the pause looks whether the player is still in the field, in seconds.
local LOOK_SECONDS = 0.2

-- For use inside a Vide component. Returns a source that says it.
local function PopBusy(): () -> boolean
	local player = Players.LocalPlayer
	local function playing(): boolean
		return player:GetAttribute(ParkRules.PLAYING_ATTRIBUTE) ~= nil
	end
	local busy = Vide.source(playing())

	local endedAt = 0
	local function nextRoundComing(): boolean
		local _, root = Bodies.living(player.Character)
		return root ~= nil and LobbyActivityRules.nextRoundComing(root.Position, os.clock() - endedAt)
	end
	local pause: thread? = nil
	local function stopPause()
		if pause ~= nil and coroutine.status(pause) == "suspended" then
			task.cancel(pause)
		end
		pause = nil
	end

	Vide.cleanup(player:GetAttributeChangedSignal(ParkRules.PLAYING_ATTRIBUTE):Connect(function()
		stopPause()
		if playing() then
			busy(true)
			return
		end
		endedAt = os.clock()
		pause = task.spawn(function()
			while nextRoundComing() do
				task.wait(LOOK_SECONDS)
			end
			busy(false)
		end)
	end))
	Vide.cleanup(stopPause)
	return busy
end

return PopBusy
