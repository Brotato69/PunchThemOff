--!strict

-- When a new player is put in front of their training dummy, the camera turns behind their character once, looking over
-- their shoulder at the dummy and the sign that counts the punches. It keeps its distance, and the player can turn it as
-- always.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LobbyActivityRules = require(ReplicatedStorage.Shared.Game.LobbyActivityRules)

local TutorialView = {}

-- How far down the camera looks on the character, and how far to the left of the dummy it looks, in degrees: enough to
-- see the dummy next to the character, while walking forward still leads to it.
local PITCH = 25
local TURN = 18

local function turnToDummy()
	local camera = Workspace.CurrentCamera
	if camera == nil or camera.CameraType ~= Enum.CameraType.Custom then
		return
	end
	-- (Every tutorial place looks the same way: out over the water.)
	local place = LobbyActivityRules.tutorialFrames(1)
	local focus = camera.Focus.Position
	local distance = (focus - camera.CFrame.Position).Magnitude
	camera.CFrame = CFrame.new(focus)
		* place.Rotation
		* CFrame.Angles(0, math.rad(TURN), 0)
		* CFrame.Angles(math.rad(-PITCH), 0, 0)
		* CFrame.new(0, 0, distance)
end

function TutorialView.start()
	local player = Players.LocalPlayer
	local attribute = LobbyActivityRules.TUTORIAL_ATTRIBUTE
	local had = player:GetAttribute(attribute) ~= nil
	if had then
		turnToDummy()
	end
	player:GetAttributeChangedSignal(attribute):Connect(function()
		local has = player:GetAttribute(attribute) ~= nil
		if has and not had then
			turnToDummy()
		end
		had = has
	end)
end

return TutorialView
