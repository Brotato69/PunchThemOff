--!strict

-- Decides who is out, on the server (adapted from Bombastic's Elimination). A fighter whose feet touch the water, or
-- who is thrown onto the lobby, is out at once, and the last player who hit them (recently) gets the credit. A fighter
-- who dies any other way (by resetting) is out too, and the credit still goes to whoever hit them recently, so a reset
-- cannot take a knock-off away. A body that went out is taken away after the splash, and the player watches the rest
-- of the fight. A fighter who has had no living body for a moment is out too, so nothing can ever keep a fight going for
-- ever (see MissingBodies).
--
-- A player who is not fighting and walks into the water is simply put back on the lobby pad.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AvatarGeometry = require(ReplicatedStorage.Shared.Game.AvatarGeometry)
local Bodies = require(ReplicatedStorage.Shared.Game.Bodies)
local KnockRules = require(ReplicatedStorage.Shared.Game.KnockRules)
local Log = require(ReplicatedStorage.Shared.Log)
local Phase = require(ReplicatedStorage.Shared.Game.Phase)
local Safely = require(ReplicatedStorage.Shared.Safely)
local Trove = require(ReplicatedStorage.Packages.Trove)
local WaterRules = require(ReplicatedStorage.Shared.Game.WaterRules)
local Fighters = require(script.Parent.Fighters)
local MatchService = require(script.Parent.MatchService)
local MissingBodies = require(script.Parent.MissingBodies)

export type Options = {
	match: MatchService.Controller,
	fighters: Fighters.Fighters,
	waterTop: number,
	-- Whether feet at this point stand on the lobby floor.
	isOnLobby: (feet: Vector3) -> boolean,
	-- Who gets the credit when this fighter goes out at `at`, if anyone.
	creditFor: (userId: number, at: number) -> number?,
	-- Told when a fighter went into the water here while they were still down from a punch, and who gets the credit (for
	-- the knockout replay). Not when they walked in, reset or went out in any other way.
	onKnockedIntoWater: ((userId: number, by: number, at: number, place: Vector3) -> ())?,
	-- A player who is not fighting touched the water: put them back.
	backToLobby: (player: Player, character: Model) -> (),
	-- How long a body that went out stays before it is taken away, in seconds.
	removeBodySeconds: number,
	-- How long a fighter may be without a living body during the fight, in seconds.
	missingBodySeconds: number,
}

export type Elimination = {
	-- Watches a fighter's body (a player's character, or a test fighter): when it dies during the match, the fighter is
	-- out.
	watch: (userId: number, character: Model) -> (),
	stop: () -> (),
}

local Elimination = {}

function Elimination.start(options: Options): Elimination
	local trove = Trove.new()
	local match = options.match
	-- When each body touched the water (or the lobby). Weak, so a removed body is forgotten by itself.
	local wentOutAt: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
	-- Where on the water a body went in that was still down from a punch.
	local knockedInAt: { [Model]: Vector3 } = setmetatable({}, { __mode = "k" }) :: any
	local missing = MissingBodies.new(options.missingBodySeconds)

	local function removeBody(userId: number, character: Model)
		task.delay(options.removeBodySeconds, function()
			local player = Players:GetPlayerByUserId(userId)
			if player ~= nil and player.Character == character then
				player.Character = nil
			end
			character:Destroy()
		end)
	end

	local function watch(userId: number, character: Model)
		task.spawn(function()
			local humanoid = character:WaitForChild("Humanoid", 10)
			if humanoid == nil or not humanoid:IsA("Humanoid") then
				return
			end
			humanoid.Died:Connect(function()
				if not match.isAlive(userId) then
					return
				end
				-- A fighter who touched the water (or the lobby) went out right then; any other death (a reset) is now.
				-- Either way the last player who hit them recently gets the credit, so resetting cannot take it away.
				local at = wentOutAt[character] or os.clock()
				local by = options.creditFor(userId, at)
				match.eliminate(userId, by, at)
				removeBody(userId, character)
				local place: Vector3? = knockedInAt[character]
				local tell = options.onKnockedIntoWater
				if by ~= nil and place ~= nil and tell ~= nil then
					Safely.run("Elimination", function()
						tell(userId, by, at, place)
					end)
				end
			end)
		end)
	end

	-- A fighter whose body has been gone since `since` is out from that moment, like anyone else.
	local function outWithoutBody(userId: number, name: string, character: Model?, since: number)
		local at = if character ~= nil then wentOutAt[character] or since else since
		Log.warn("Elimination", `{name} has no living body any more, so is out`)
		match.eliminate(userId, options.creditFor(userId, at), at)
		if character ~= nil then
			removeBody(userId, character)
		end
	end

	trove:Connect(RunService.Heartbeat, function()
		-- Everyone touching the water in the same frame went out at exactly the same moment (an exact tie).
		local now = os.clock()
		Safely.run("Elimination", function()
			for _, entry in options.fighters.everyone() do
				local character = entry.character
				local humanoid, root = Bodies.living(character)
				local fighting = match.state().phase == Phase.Fight and match.isAlive(entry.userId)
				local since = missing.check(entry.userId, humanoid ~= nil or not fighting, now)
				if since ~= nil then
					outWithoutBody(entry.userId, entry.name, character, since)
				end
				if character == nil or humanoid == nil or root == nil then
					continue
				end
				local feetHeight =
					WaterRules.feetHeight(root.Position.Y, root.Size.Y, AvatarGeometry.hipHeight(humanoid))
				local inWater = WaterRules.touches(feetHeight, options.waterTop)
				if match.isAlive(entry.userId) then
					local feet = Vector3.new(root.Position.X, feetHeight, root.Position.Z)
					if inWater or options.isOnLobby(feet) then
						wentOutAt[character] = now
						if
							inWater
							and match.state().phase == Phase.Fight
							and character:GetAttribute(KnockRules.DOWN_ATTRIBUTE) == true
						then
							knockedInAt[character] = Vector3.new(root.Position.X, options.waterTop, root.Position.Z)
						end
						-- Out: the body dies, which the watcher above turns into the elimination.
						humanoid.Health = 0
					end
				elseif inWater and not entry.isTestFighter then
					local player = Players:GetPlayerByUserId(entry.userId)
					if player ~= nil then
						options.backToLobby(player, character)
					end
				end
			end
		end)
	end)

	return {
		watch = watch,
		stop = function()
			trove:Destroy()
		end,
	}
end

return Elimination
