--!strict

-- What happens in the world when the match changes phase (adapted from Bombastic's MatchEffects): the fighters are put
-- on their start spots and locked for the 3-2-1, let go at "GO!", and everyone goes back to the lobby once the winner's
-- name has shown. Every fighter starts the match at 0% damage.
--
-- Each fighter is handled on their own: if something goes wrong with one, that is logged, and the others are still put
-- on their spots, let go and brought back.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local AvatarGeometry = require(ReplicatedStorage.Shared.Game.AvatarGeometry)
local Log = require(ReplicatedStorage.Shared.Log)
local MatchMachine = require(ReplicatedStorage.Shared.Game.MatchMachine)
local Phase = require(ReplicatedStorage.Shared.Game.Phase)
local Safely = require(ReplicatedStorage.Shared.Safely)
local Arena = require(script.Parent.Parent.Arena.Arena)
local SpotKeeper = require(script.Parent.Parent.Arena.SpotKeeper)
local TestFighters = require(script.Parent.Parent.Dummies.TestFighters)
local CharacterControl = require(script.Parent.CharacterControl)
local Fighters = require(script.Parent.Fighters)
local MatchListener = require(script.Parent.MatchListener)

type State = MatchMachine.State

export type Options = {
	arena: Arena.Arena,
	fighters: Fighters.Fighters,
	-- Nil outside Studio.
	testFighters: TestFighters.TestFighters?,
	control: CharacterControl.Control,
	-- Sets the damage kept under this body id back to 0%.
	resetDamage: (id: string) -> (),
	-- Gives a player a fresh character in the lobby.
	toLobby: (player: Player) -> (),
	-- A test fighter's body is in place on its spot (to watch it for falls).
	onTestFighter: (userId: number, body: Model) -> (),
	-- A test fighter could not be put in the match, so it is out.
	onTestFighterFailed: (userId: number) -> (),
}

local MatchFlow = {}

function MatchFlow.new(options: Options): MatchListener.Listener
	local arena, fighters, testFighters, control =
		options.arena, options.fighters, options.testFighters, options.control

	local function isTestFighter(userId: number): boolean
		return testFighters ~= nil and testFighters.isTestFighter(userId)
	end

	-- Takes away (or gives back) a player's walking and jumping. While locked, the server also holds the character, so
	-- a cheater's computer cannot walk it off the spot anyway (see CharacterControl).
	local function setMovement(character: Model, movement: Phase.Movement)
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid == nil then
			return
		end
		local free = movement == "Free"
		humanoid.WalkSpeed = if free then StarterPlayer.CharacterWalkSpeed else 0
		humanoid.JumpHeight = if free then StarterPlayer.CharacterJumpHeight else 0
		character:SetAttribute(Phase.LOCKED_ATTRIBUTE, if free then nil else true)
		if free then
			control.release(character, "Locked")
		else
			control.hold(character, "Locked")
		end
	end

	local function placePlayer(character: Model, spot: number)
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local root = character:FindFirstChild("HumanoidRootPart")
		if humanoid == nil or root == nil or not root:IsA("BasePart") then
			return
		end
		character:PivotTo(arena.standOn(spot, AvatarGeometry.hipHeight(humanoid), root.Size.Y))
		Log.debug("Match", `{character.Name} stands on start spot {spot}`)
		-- Whatever speed the player had in the lobby does not come along onto the platform.
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end

	local function placeTestFighter(userId: number, spot: number)
		local fightersInStudio = testFighters
		if fightersInStudio == nil then
			return
		end
		task.spawn(function()
			local ok = Safely.run("Match", function()
				local body = fightersInStudio.spawn(userId, function(hipHeight: number, rootHeight: number): CFrame
					return arena.standOn(spot, hipHeight, rootHeight)
				end)
				options.onTestFighter(userId, body)
				Log.debug("Match", `{body.Name} stands on start spot {spot}`)
			end)
			if not ok then
				options.onTestFighterFailed(userId)
			end
		end)
	end

	-- Every fighter goes to a start spot, spread out as far apart as possible.
	local function placeOnSpots(state: State)
		local spots = SpotKeeper.new(arena.spotCount)
		Safely.each("Match", state.fighters, function(_: number, userId: number)
			local spot = spots.take(userId)
			if spot == nil then
				Log.warn("Match", `No free start spot for fighter {userId}`)
				return
			end
			if isTestFighter(userId) then
				placeTestFighter(userId, spot)
			else
				local character = fighters.characterOf(userId)
				if character ~= nil then
					placePlayer(character, spot)
				end
			end
		end)
	end

	-- Everyone who fought goes back to the lobby with a fresh character (the winner too), and the platform is put
	-- back together for the next match.
	local function backToLobby(finished: State)
		Safely.each("Match", finished.fighters, function(_: number, userId: number)
			options.resetDamage(tostring(userId))
			if testFighters ~= nil and isTestFighter(userId) then
				testFighters.remove(userId)
			else
				local player = Players:GetPlayerByUserId(userId)
				if player ~= nil then
					options.toLobby(player)
				end
			end
		end)
		arena.rebuild()
	end

	local function onStateChanged(state: State, previous: State)
		if state.phase == previous.phase then
			return
		end

		if state.phase == Phase.Intro then
			Safely.each("Match", state.fighters, function(_: number, userId: number)
				options.resetDamage(tostring(userId))
			end)
			placeOnSpots(state)
		end

		-- Locked for the 3-2-1, free from "GO!". The winner is let go too, even if the match ended during the 3-2-1.
		if Phase.isMatchPhase(state.phase) or state.phase == Phase.Winner then
			Safely.each("Match", state.alive, function(_: number, userId: number)
				local character = if isTestFighter(userId) then nil else fighters.characterOf(userId)
				if character ~= nil then
					setMovement(character, Phase.movement(state.phase))
				end
			end)
		end

		if state.phase == Phase.Waiting and previous.phase == Phase.Winner then
			backToLobby(previous)
		end
	end

	return { onStateChanged = onStateChanged }
end

return MatchFlow
