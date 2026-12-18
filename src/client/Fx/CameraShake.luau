--!strict

-- What a hit feels like on this player's screen (adapted from Bombastic): the camera shakes and the picture zooms in
-- for a moment, both bigger for a bigger hit (the numbers come from ImpactRules). The player who was hit feels all of
-- it, the one who punched a share. It moves the camera through the character's camera offset and nudges the field of
-- view, and afterwards puts both back exactly as they were. With the Screen shake switch off, nothing moves.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local ImpactRules = require(ReplicatedStorage.Shared.Game.ImpactRules)

export type CameraShake = {
	-- Shakes for a hit of this size (ImpactRules.size), of which this player feels `share` (1 = all of it).
	feel: (size: number, share: number) -> (),
}

local CameraShake = {}

function CameraShake.start(shakeOn: () -> boolean): CameraShake
	local random = Random.new()
	local settings = Config.impact
	local startedAt = 0
	local shake: ImpactRules.Shake? = nil
	local zoom: ImpactRules.Zoom? = nil
	-- The field of view before the zoom began, to put back exactly. Nil while nothing is zoomed.
	local normalFieldOfView: number? = nil
	-- The humanoid whose camera offset is moved, to put back even if the character changes meanwhile.
	local moved: Humanoid? = nil

	local function humanoid(): Humanoid?
		local character = Players.LocalPlayer.Character
		return if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
	end

	local function stop()
		if moved ~= nil and moved.Parent ~= nil then
			moved.CameraOffset = Vector3.zero
		end
		moved = nil
		local camera = Workspace.CurrentCamera
		if camera ~= nil and normalFieldOfView ~= nil then
			camera.FieldOfView = normalFieldOfView
		end
		normalFieldOfView = nil
		shake, zoom = nil, nil
	end

	RunService.RenderStepped:Connect(function()
		local currentShake, currentZoom = shake, zoom
		if currentShake == nil or currentZoom == nil then
			return
		end
		local elapsed = os.clock() - startedAt
		-- Switching the shake off while it runs ends it at once.
		if elapsed >= ImpactRules.totalSeconds(currentShake, currentZoom) or not shakeOn() then
			stop()
			return
		end
		local target = humanoid()
		if target ~= moved and moved ~= nil and moved.Parent ~= nil then
			moved.CameraOffset = Vector3.zero
		end
		moved = target
		if target ~= nil then
			local power = ImpactRules.shakeStrength(currentShake, elapsed)
			target.CameraOffset = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), 0) * power
		end
		local camera = Workspace.CurrentCamera
		if camera ~= nil and normalFieldOfView ~= nil then
			camera.FieldOfView = normalFieldOfView - ImpactRules.zoomOffset(currentZoom, elapsed)
		end
	end)

	return {
		feel = function(size: number, share: number)
			if not shakeOn() or share <= 0 then
				return
			end
			local camera = Workspace.CurrentCamera
			-- A new hit while the zoom still runs starts again from the field of view the zoom began at.
			if camera ~= nil and normalFieldOfView == nil then
				normalFieldOfView = camera.FieldOfView
			end
			local newShake = ImpactRules.shake(size, share, settings)
			-- A small hit does not cut short a bigger shake that is still going.
			local running = shake
			if running ~= nil and ImpactRules.shakeStrength(running, os.clock() - startedAt) > newShake.studs then
				return
			end
			shake = newShake
			zoom = ImpactRules.zoom(size, share, settings)
			startedAt = os.clock()
		end,
	}
end

return CameraShake
