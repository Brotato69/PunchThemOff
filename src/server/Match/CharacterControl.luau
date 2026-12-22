--!strict

-- Decides who controls a character's movement: the player's own computer or the server. (Taken from Bombastic.)
--
-- Normally a player's computer controls their character, which feels smooth but means a cheater can put the character
-- anywhere, hold it in mid-air or ignore a push. So the server takes over whenever it matters: while the character is
-- limp from a punch (and later, while the player is locked at the start of a match). A cheater's computer cannot move a
-- character the server controls.
--
-- Several things can ask for the same character at once, each with its own reason. The server keeps hold of it until
-- every reason is gone, and only then gives the movement back.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(ReplicatedStorage.Shared.Log)
local Safely = require(ReplicatedStorage.Shared.Safely)

-- "Limp": knocked down by a punch. "Locked": the 3-2-1 at the start of a match. "Airborne": the referee drops a
-- character that hung in the air (see RefereeService). "Clash": hopping back from a glove clash (see ClashHops).
export type Reason = "Limp" | "Locked" | "Airborne" | "Clash"

-- Who controls a character's movement. Real in the game, replaceable in tests.
export type Physics = {
	-- The server controls the movement of every piece of the character. Returns whether that worked.
	takeOver: (character: Model) -> boolean,
	-- Whether the server still controls every piece of the character. Roblox can hand pieces back by itself, for
	-- example when a tool is put away.
	isTakenOver: (character: Model) -> boolean,
	-- Gives the movement back to the player's computer. (A character with no player behind it, like a bot, stays with
	-- the server.)
	giveBack: (character: Model) -> (),
}

export type Control = {
	-- The server controls this character, for this reason. Safe to ask again: a character that went limp falls apart
	-- into new pieces, and each time the server takes over the pieces that are there now.
	hold: (character: Model, reason: Reason) -> (),
	-- This reason is gone. If no reason is left, the movement goes back to the player.
	release: (character: Model, reason: Reason) -> (),
	-- Whether the server controls this character right now, for any reason but `ignoring` (if given).
	isHeld: (character: Model, ignoring: Reason?) -> boolean,
	-- Takes over again any held character that Roblox handed back to a player's computer (it does that by itself when
	-- the shape of a character changes, such as when a tool is put away). Called by a loop in the real game.
	enforce: () -> (),
}

-- How often the real game checks that held characters are still held.
local ENFORCE_SECONDS = 0.2

local CharacterControl = {}

-- A character that goes limp falls apart into several pieces, and Roblox gives every new piece to the player's
-- computer. So the server has to take over every piece, and only after the character has gone limp.
local realPhysics: Physics = {
	takeOver = function(character: Model): boolean
		local allWorked = true
		for _, descendant in character:GetDescendants() do
			if descendant:IsA("BasePart") then
				-- Only works for a part that is not anchored and is in the world.
				local ok = pcall(function()
					descendant:SetNetworkOwner(nil)
				end)
				allWorked = allWorked and ok
			end
		end
		if not allWorked then
			Log.warn("Control", `The server could not take over every piece of {character.Name}`)
		end
		return allWorked
	end,
	isTakenOver = function(character: Model): boolean
		for _, descendant in character:GetDescendants() do
			if descendant:IsA("BasePart") and not descendant.Anchored then
				local ok, owner = pcall(function(): Player?
					return descendant:GetNetworkOwner()
				end)
				if ok and owner ~= nil then
					return false
				end
			end
		end
		return true
	end,
	giveBack = function(character: Model)
		local hasPlayer = Players:GetPlayerFromCharacter(character) ~= nil
		for _, descendant in character:GetDescendants() do
			if descendant:IsA("BasePart") then
				pcall(function()
					if hasPlayer then
						descendant:SetNetworkOwnershipAuto()
					else
						descendant:SetNetworkOwner(nil)
					end
				end)
			end
		end
	end,
}

local function hasRoot(character: Model): boolean
	local root = character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and root:IsA("BasePart")
end

function CharacterControl.new(physics: Physics?): Control
	local control = physics or realPhysics
	-- Per character, the reasons the server holds it for. Weak, so a removed character is forgotten by itself.
	local held: { [Model]: { [string]: boolean } } = setmetatable({}, { __mode = "k" }) :: any

	local self = {} :: Control

	function self.hold(character: Model, reason: Reason)
		local reasons = held[character]
		if reasons == nil then
			reasons = {}
			held[character] = reasons
		end
		reasons[reason] = true

		if character.Parent ~= nil and hasRoot(character) then
			control.takeOver(character)
		end
	end

	function self.release(character: Model, reason: Reason)
		local reasons = held[character]
		if reasons == nil then
			return
		end
		reasons[reason] = nil

		if next(reasons) ~= nil then
			return
		end
		held[character] = nil
		if character.Parent ~= nil and hasRoot(character) then
			control.giveBack(character)
		end
	end

	function self.isHeld(character: Model, ignoring: Reason?): boolean
		local reasons = held[character]
		if reasons == nil then
			return false
		end
		for reason in reasons do
			if reason ~= ignoring then
				return true
			end
		end
		return false
	end

	function self.enforce()
		for character in held do
			if character.Parent ~= nil and hasRoot(character) and not control.isTakenOver(character) then
				control.takeOver(character)
			end
		end
	end

	return self
end

-- The one the real game shares, so every part of the server agrees on who holds which character.
local shared: Control? = nil

function CharacterControl.default(): Control
	if shared == nil then
		local created = CharacterControl.new(nil)
		shared = created
		-- If one round of enforcing fails, it is logged and the next one still happens: this is what keeps the server in
		-- charge of a limp or hanging character, so it must never stop for good.
		Safely.loop("Control", ENFORCE_SECONDS, created.enforce)
	end
	return shared :: Control
end

return CharacterControl
