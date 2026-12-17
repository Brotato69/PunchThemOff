--!strict

-- Spectating (Bombastic's, cut down to what this game needs). A player knocked out of the running match watches the
-- fighters who are still in it: Roblox's normal camera follows one of them, and the arrows on screen switch between
-- them. Everything happens on this player's own screen; the server is told nothing.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Charm = require(ReplicatedStorage.Packages.Charm)
local Damages = require(ReplicatedStorage.Shared.Game.Damages)
local MatchStore = require(ReplicatedStorage.Shared.Game.MatchStore)
local Role = require(ReplicatedStorage.Shared.Game.Role)
local Safely = require(ReplicatedStorage.Shared.Safely)

export type Spectator = {
	-- Whether this player is watching a fighter now, and the fighter's name.
	watching: () -> boolean,
	name: () -> string,
	-- Whether there is another fighter to switch to.
	canSwitch: () -> boolean,
	next: () -> (),
	previous: () -> (),
}

-- How often the camera is checked, in seconds (a fighter's body can appear a moment after the match says they are in).
local CHECK_SECONDS = 0.25

local Spectator = {}

-- A fighter's body: a player's character, or a test fighter (found by the id it carries).
local function characterOf(userId: number): Model?
	local player = Players:GetPlayerByUserId(userId)
	if player ~= nil then
		return player.Character
	end
	local id = tostring(userId)
	for _, tagged in CollectionService:GetTagged(Damages.PUNCHABLE_TAG) do
		if tagged:IsA("Model") and tagged:GetAttribute(Damages.BODY_ID_ATTRIBUTE) == id then
			return tagged
		end
	end
	return nil
end

local function nameOf(userId: number): string
	local player = Players:GetPlayerByUserId(userId)
	if player ~= nil then
		return player.DisplayName
	end
	local character = characterOf(userId)
	local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
	return if humanoid ~= nil and humanoid.DisplayName ~= "" then humanoid.DisplayName else "Fighter"
end

local function setCameraSubject(humanoid: Humanoid?)
	local camera = workspace.CurrentCamera
	if camera ~= nil and humanoid ~= nil and camera.CameraSubject ~= humanoid then
		camera.CameraSubject = humanoid
	end
end

function Spectator.start(store: MatchStore.MatchStore): Spectator
	local myId = Players.LocalPlayer.UserId
	local myKey = tostring(myId)

	local role = Charm.computed(function(): Role.Role
		return Role.of(store.phase(), store.alive()[myKey] == true, store.fighters()[myKey] == true)
	end)
	-- The fighters that can be watched, in the order the arrows go through them.
	local candidates = Charm.computed(function(): { number }
		local list: { number } = {}
		for key, isAlive in store.alive() do
			local userId = tonumber(key)
			if isAlive and userId ~= nil and userId ~= myId then
				table.insert(list, userId)
			end
		end
		table.sort(list)
		return list
	end)

	local getTarget, setTarget = Charm.signal(nil :: number?)
	local getName, setName = Charm.signal("")

	local function watch(userId: number?)
		setTarget(userId)
		setName(if userId ~= nil then nameOf(userId) else "")
		if userId == nil then
			-- Back to this player's own character, if they have one.
			local character = Players.LocalPlayer.Character
			setCameraSubject(if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil)
		end
	end

	-- Starts watching when the player is knocked out, moves on when the one watched is out too, and stops when the
	-- match is over.
	local function refresh()
		local list = candidates()
		if role() ~= Role.Out or #list == 0 then
			if getTarget() ~= nil then
				watch(nil)
			end
			return
		end
		local current = getTarget()
		if current == nil or table.find(list, current) == nil then
			watch(list[1])
		end
	end
	Charm.subscribe(role, refresh)
	Charm.subscribe(candidates, refresh)

	-- Points the camera at the fighter watched, also when their body only just appeared.
	Safely.loop("Spectate", CHECK_SECONDS, function()
		local target = getTarget()
		if target == nil then
			return
		end
		local character = characterOf(target)
		setCameraSubject(if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil)
	end)

	local function step(offset: number)
		local list = candidates()
		if #list == 0 or getTarget() == nil then
			return
		end
		local index = table.find(list, getTarget() :: number) or 1
		watch(list[((index - 1 + offset) % #list) + 1])
	end

	return {
		watching = function(): boolean
			return getTarget() ~= nil
		end,
		name = getName,
		canSwitch = function(): boolean
			return #candidates() > 1
		end,
		next = function()
			step(1)
		end,
		previous = function()
			step(-1)
		end,
	}
end

return Spectator
