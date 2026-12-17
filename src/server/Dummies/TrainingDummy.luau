--!strict

-- The training dummy in the lobby. New players punch it as their whole tutorial, and anyone can punch it while they
-- wait. It takes damage and is thrown like a player, gets back up, and a moment after it lands in the water a fresh one
-- stands in its spot at 0%.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Damages = require(ReplicatedStorage.Shared.Game.Damages)
local LobbyLayout = require(ReplicatedStorage.Shared.Game.LobbyLayout)
local Safely = require(ReplicatedStorage.Shared.Safely)
local Dummy = require(script.Parent.Dummy)

local TrainingDummy = {}

-- The id its damage is kept under.
TrainingDummy.bodyId = "TrainingDummy"

-- How often the dummy is checked, in seconds.
local CHECK_SECONDS = 0.25

-- Sandy skin, a bright orange shirt and blue trousers, so it stands out on the sand and looks nothing like a player.
local LOOK: Dummy.Look = {
	displayName = "Training Dummy",
	skin = Color3.fromRGB(255, 204, 128),
	shirt = Color3.fromRGB(255, 140, 64),
	pants = Color3.fromRGB(90, 140, 220),
}

-- Whether this body is the training dummy.
function TrainingDummy.is(body: Instance): boolean
	return body:GetAttribute(Damages.BODY_ID_ATTRIBUTE) == TrainingDummy.bodyId
end

-- Keeps one dummy in the lobby for as long as the server runs. `onSpawned` is told every time a fresh one stands there
-- (to set its damage back to 0%).
function TrainingDummy.start(waterTop: number, onSpawned: (dummy: Model) -> ())
	local feet = LobbyLayout.dummyFrame(Config.lobby)
	local function build(): Model
		local dummy = Dummy.build({
			look = LOOK,
			name = "TrainingDummy",
			bodyId = TrainingDummy.bodyId,
			place = function(hipHeight: number, rootHeight: number): CFrame
				return feet + Vector3.new(0, hipHeight + rootHeight / 2, 0)
			end,
		})
		onSpawned(dummy)
		return dummy
	end

	task.spawn(function()
		local dummy: Model? = nil
		Safely.run("TrainingDummy", function()
			dummy = build()
		end)
		while true do
			task.wait(CHECK_SECONDS)
			Safely.run("TrainingDummy", function()
				local current = dummy
				if current == nil or Dummy.isOut(current, waterTop) then
					if current ~= nil then
						task.wait(Config.lobby.dummyRespawnSeconds)
						current:Destroy()
					end
					dummy = nil
					dummy = build()
				end
			end)
		end
	end)
end

return TrainingDummy
