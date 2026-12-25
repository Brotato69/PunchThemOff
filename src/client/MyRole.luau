--!strict

-- What this player is doing right now (see Role), worked out in one place for every part of the screen. It also keeps
-- track of whether the player has a living character: a knocked-out player only gets one again by going back to the
-- lobby, and is then in the lobby instead of watching.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Charm = require(ReplicatedStorage.Packages.Charm)
local MatchStore = require(ReplicatedStorage.Shared.Game.MatchStore)
local Role = require(ReplicatedStorage.Shared.Game.Role)

local MyRole = {}

function MyRole.start(store: MatchStore.MatchStore): () -> Role.Role
	local player = Players.LocalPlayer
	local myKey = tostring(player.UserId)
	local hasBody, setHasBody = Charm.signal(false)
	-- Hears the player's body die. Taken away together with that body: a signal that knows its own body would keep it
	-- in memory (see Bodies.all).
	local died: RBXScriptConnection? = nil

	local function stopListening()
		if died ~= nil then
			died:Disconnect()
			died = nil
		end
	end

	local function track(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid == nil or not humanoid:IsA("Humanoid") or player.Character ~= character then
			return
		end
		setHasBody(humanoid.Health > 0)
		stopListening()
		died = humanoid.Died:Connect(function()
			if player.Character == character then
				setHasBody(false)
			end
		end)
	end

	player.CharacterAdded:Connect(function(character: Model)
		task.spawn(track, character)
	end)
	player.CharacterRemoving:Connect(function(character: Model)
		if player.Character == nil or player.Character == character then
			stopListening()
			setHasBody(false)
		end
	end)
	local character = player.Character
	if character ~= nil then
		task.spawn(track, character)
	end

	local role = Charm.computed(function(): string
		return Role.of(store.phase(), store.alive()[myKey] == true, store.fighters()[myKey] == true, hasBody())
	end)
	-- Charm widens the role to plain text, so it is given its exact type here.
	return role :: () -> Role.Role
end

return MyRole
