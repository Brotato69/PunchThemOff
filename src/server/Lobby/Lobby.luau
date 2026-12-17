--!strict

-- Builds the lobby island next to the arena: a sandy floor over the water, the pad where players appear (facing the
-- training dummy), and an empty, marked spot kept free for the owner's lobby mini-game. The training dummy and the
-- menus are added by other parts of the game. There are no fences: a player who walks into the water is put back on
-- the pad.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local LobbyLayout = require(ReplicatedStorage.Shared.Game.LobbyLayout)

local Lobby = {}

export type Lobby = {
	model: Model,
	-- Where a character's body (HumanoidRootPart) goes to stand on the pad facing the training dummy, given the
	-- character's hip height and the height of its body part.
	spawnFrame: (hipHeight: number, rootHeight: number) -> CFrame,
	-- Whether feet at this point stand on the lobby floor.
	isStandingOn: (feet: Vector3) -> boolean,
}

local SAND_COLOR = Color3.fromRGB(246, 215, 150)
local ROCK_COLOR = Color3.fromRGB(196, 160, 112)
local PAD_COLOR = Color3.fromRGB(255, 255, 255)
local MINI_GAME_COLOR = Color3.fromRGB(110, 200, 235)
-- How thick the sand on top is, how far the island's rock goes down (to the seabed), and how far the rock is set in
-- from the edge of the sand, in studs.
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

-- The words on the mini-game spot, so it is clear it is kept free on purpose.
local function addSign(part: BasePart, text: string)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextTransparency = 0.2
	label.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0.15, 0)
	padding.PaddingRight = UDim.new(0.15, 0)
	padding.PaddingTop = UDim.new(0.3, 0)
	padding.PaddingBottom = UDim.new(0.3, 0)
	padding.Parent = label
	label.Parent = gui
	gui.Parent = part
end

-- Builds the lobby from `settings` (Config.lobby unless given) into `parent` (the world unless given). `preview` makes
-- a copy to look at while editing in Studio: the pad is then a plain part, not a real spawn.
function Lobby.build(settings: Config.LobbySettings?, parent: Instance?, preview: boolean?): Lobby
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

	-- The pad faces the training dummy, and players appear on it facing the same way.
	local padFrame = LobbyLayout.spawnFrame(options) + Vector3.new(0, MARK_HEIGHT / 2, 0)
	local pad: BasePart
	if preview == true then
		pad =
			block("SpawnPad", Vector3.new(PAD_SIZE, MARK_HEIGHT, PAD_SIZE), padFrame, PAD_COLOR, Enum.Material.Plastic)
	else
		local spawn = Instance.new("SpawnLocation")
		spawn.Name = "SpawnPad"
		spawn.Anchored = true
		spawn.Size = Vector3.new(PAD_SIZE, MARK_HEIGHT, PAD_SIZE)
		spawn.CFrame = padFrame
		spawn.Color = PAD_COLOR
		spawn.Material = Enum.Material.Plastic
		spawn.TopSurface = Enum.SurfaceType.Smooth
		spawn.BottomSurface = Enum.SurfaceType.Smooth
		spawn.Neutral = true
		-- No shield after appearing: players only appear in the lobby, where nobody can be hit.
		spawn.Duration = 0
		pad = spawn
	end
	pad.Transparency = 0.3
	pad.CanTouch = false
	pad.Parent = model

	local miniGame = block(
		"MiniGameSpot",
		Vector3.new(options.miniGameSize.X, MARK_HEIGHT, options.miniGameSize.Y),
		CFrame.new(options.center + options.miniGameOffset + Vector3.new(0, MARK_HEIGHT / 2, 0)),
		MINI_GAME_COLOR,
		Enum.Material.SmoothPlastic
	)
	miniGame.Transparency = 0.5
	marking(miniGame)
	addSign(miniGame, "Mini-game coming soon")
	miniGame.Parent = model

	model.PrimaryPart = sand
	model.Parent = parent or Workspace

	return {
		model = model,
		spawnFrame = function(hipHeight: number, rootHeight: number): CFrame
			return LobbyLayout.spawnFrame(options) + Vector3.new(0, MARK_HEIGHT + hipHeight + rootHeight / 2 + 0.1, 0)
		end,
		isStandingOn = function(feet: Vector3): boolean
			return LobbyLayout.isStandingOn(options, feet)
		end,
	}
end

return Lobby
