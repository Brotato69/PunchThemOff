--!strict

-- Builds the lobby island next to the arena: the flat floor players stand on, the rock under it, and the pad where they
-- appear, facing the arena. LobbyArt then draws the island over it: the sand, the field of Punch-a-Pop, the cliffs,
-- plants and flags. The dummies, the pops and the menus are added by other parts of the game. There are no fences: a
-- player who walks into the water is put back on the pad.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local LobbyLayout = require(ReplicatedStorage.Shared.Game.LobbyLayout)
local LobbyArt = require(script.Parent.LobbyArt)

local Lobby = {}

export type Lobby = {
	model: Model,
	-- Where a character's body (HumanoidRootPart) goes to stand on the pad facing the arena, given the character's hip
	-- height and the height of its body part.
	spawnFrame: (hipHeight: number, rootHeight: number) -> CFrame,
	-- Whether feet at this point stand on the lobby floor.
	isStandingOn: (feet: Vector3) -> boolean,
}

local SAND_COLOR = Color3.fromRGB(246, 215, 150)
local ROCK_COLOR = Color3.fromRGB(196, 160, 112)
local PAD_COLOR = Color3.fromRGB(255, 255, 255)
local PARK_COLOR = Color3.fromRGB(27, 194, 214)
-- How thick the floor is, how far the island's rock goes down (to the seabed), and how far the rock is set in from the
-- edge of the floor, in studs.
local SAND_THICKNESS = 2
local ROCK_DEPTH = 40
local ROCK_INSET = 2
-- The pad where players appear, and how high the markings stick out of the sand, in studs.
local PAD_SIZE = 8
local MARK_HEIGHT = 0.2

local function block(name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

-- A flat marking on the floor that nothing bumps into.
local function marking(part: BasePart)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
end

-- Makes the floor invisible without changing anything else about it: it is drawn as a speck, but it is as solid as
-- before. (A see-through part would let the camera sink under the floor.)
local function hideLook(floor: BasePart)
	local speck = Instance.new("SpecialMesh")
	speck.MeshType = Enum.MeshType.Brick
	speck.Scale = Vector3.one * 0.001
	speck.Parent = floor
	floor.CastShadow = false
end

-- Builds the lobby from `settings` (Config.lobby unless given) into `parent` (the world unless given). `plain` leaves the
-- artwork out, for tests.
function Lobby.build(settings: Config.LobbySettings?, parent: Instance?, plain: boolean?): Lobby
	local options = settings or Config.lobby
	local width, depth = options.size.X, options.size.Y

	local model = Instance.new("Model")
	model.Name = "Lobby"

	local sand = block(
		"Floor",
		Vector3.new(width, SAND_THICKNESS, depth),
		CFrame.new(options.center - Vector3.new(0, SAND_THICKNESS / 2, 0)),
		SAND_COLOR,
		Enum.Material.Sand
	)
	sand.Parent = model
	local rock = block(
		"Rock",
		Vector3.new(width - ROCK_INSET * 2, ROCK_DEPTH, depth - ROCK_INSET * 2),
		CFrame.new(options.center - Vector3.new(0, SAND_THICKNESS + ROCK_DEPTH / 2, 0)),
		ROCK_COLOR,
		Enum.Material.Sandstone
	)
	rock.Parent = model

	-- Players appear on the pad facing the way it looks.
	local pad = Instance.new("SpawnLocation")
	pad.Name = "SpawnPad"
	pad.Anchored = true
	pad.Size = Vector3.new(PAD_SIZE, MARK_HEIGHT, PAD_SIZE)
	pad.CFrame = LobbyLayout.spawnFrame(options) + Vector3.new(0, MARK_HEIGHT / 2, 0)
	pad.Color = PAD_COLOR
	pad.Material = Enum.Material.Plastic
	pad.TopSurface = Enum.SurfaceType.Smooth
	pad.BottomSurface = Enum.SurfaceType.Smooth
	pad.Transparency = 0.3
	pad.Neutral = true
	-- No shield after appearing: players only appear in the lobby, where nobody can be hit.
	pad.Duration = 0
	marking(pad)
	pad.Parent = model

	local parkFloor = block(
		"ParkFloor",
		Vector3.new(options.miniGameSize.X, MARK_HEIGHT, options.miniGameSize.Y),
		CFrame.new(options.center + options.miniGameOffset + Vector3.new(0, MARK_HEIGHT / 2, 0)),
		PARK_COLOR,
		Enum.Material.SmoothPlastic
	)
	marking(parkFloor)
	parkFloor.Parent = model

	model.PrimaryPart = sand
	model.Parent = parent or Workspace

	if plain ~= true then
		-- Drawing the island takes Roblox a few seconds. The game does not wait for it: until then (and if it fails) the
		-- plain floor, field and pad above are there.
		task.spawn(function()
			if LobbyArt.build(model, options) then
				hideLook(sand)
				pad.Transparency = 1
				parkFloor:Destroy()
			end
		end)
	end

	return {
		model = model,
		spawnFrame = function(hipHeight: number, rootHeight: number): CFrame
			return LobbyLayout.spawnFrame(options) + Vector3.new(0, hipHeight + rootHeight / 2 + 0.1, 0)
		end,
		isStandingOn = function(feet: Vector3): boolean
			return LobbyLayout.isStandingOn(options, feet)
		end,
	}
end

return Lobby
