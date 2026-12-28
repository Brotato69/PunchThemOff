--!strict

-- The lobby's artwork, after the owner's concept picture (docs/codex/reference/Glove-Bay-Lobby-Concept.png): where every
-- plant, flag and rock of the island stands, and the figures and signs that other parts of the lobby ask for. All of it
-- is made from plain Roblox parts by the modules in Art, when the server starts; no pictures or models from outside.
--
-- It is only there to look at. The floor, the punches and the rewards never depend on it: nothing bumps into it, and if
-- a piece of it cannot be made, the lobby works without it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Safely = require(ReplicatedStorage.Shared.Safely)
local Emblem = require(script.Parent.Art.Emblem)
local Figures = require(script.Parent.Art.Figures)
local Island = require(script.Parent.Art.Island)
local Plants = require(script.Parent.Art.Plants)
local Props = require(script.Parent.Art.Props)
local Shapes = require(script.Parent.Art.Shapes)

local LobbyArt = {}

export type CounterSign = Props.CounterSign

LobbyArt.FOLDER_NAME = "GloveBayArt"
LobbyArt.DUMMY_SKIN = Figures.DUMMY_SKIN
LobbyArt.DUMMY_SHIRT = Figures.DUMMY_SHIRT
LobbyArt.GOLD = Figures.GOLD

-- Where everything stands: across (X) and along (Z) from the middle of the island, in studs. The arena is on the side
-- with the lowest Z. All of it is at the edge, out of the way of the holes, the hopping dummies and the training dummies.
type Palm = { at: Vector2, height: number, lean: Vector3, turn: number, size: number }
local PALMS: { Palm } = {
	{ at = Vector2.new(-28.6, -20.4), height = 9.8, lean = Vector3.new(-1.7, 0, 0.2), turn = 20, size = 0.92 },
	{ at = Vector2.new(30, -20.4), height = 9.8, lean = Vector3.new(1.9, 0, 0.2), turn = 70, size = 0.92 },
	{ at = Vector2.new(-30.4, 21.2), height = 7.6, lean = Vector3.new(-3, 0, 2), turn = 40, size = 0.74 },
	{ at = Vector2.new(26.6, 20.8), height = 7.6, lean = Vector3.new(2.4, 0, 1.4), turn = 0, size = 0.74 },
}

type Tuft = { at: Vector2, size: number, turn: number, flowers: { Vector3 }? }
local FLOWER = Vector3.new(0.1, 0.95, 1.05)
local TUFTS: { Tuft } = {
	-- Along the waterfront on the arena's side.
	{ at = Vector2.new(-30.4, -18.6), size = 1, turn = 30, flowers = { FLOWER } },
	{ at = Vector2.new(-26.6, -20.9), size = 0.9, turn = 70 },
	{ at = Vector2.new(-5.4, -21), size = 1.05, turn = 0, flowers = { FLOWER } },
	{ at = Vector2.new(5.6, -21.2), size = 0.95, turn = 40 },
	{ at = Vector2.new(13.2, -21), size = 1.05, turn = 100, flowers = { FLOWER } },
	{ at = Vector2.new(28, -20.9), size = 0.85, turn = 20, flowers = { FLOWER } },
	{ at = Vector2.new(31, -18.4), size = 0.8, turn = 60 },
	-- Along the left side and the front.
	{ at = Vector2.new(-31.2, -1.2), size = 0.85, turn = 15 },
	{ at = Vector2.new(-26.6, 21.2), size = 1, turn = 55, flowers = { FLOWER } },
	{ at = Vector2.new(1.4, 20.6), size = 0.95, turn = 10 },
	{ at = Vector2.new(23, 20.7), size = 1.2, turn = 10, flowers = { FLOWER } },
	{ at = Vector2.new(20.4, 21.2), size = 0.6, turn = 80 },
	{ at = Vector2.new(30.6, 21), size = 0.7, turn = 33 },
}

-- Flags, and to which side their cloth blows (away from the island).
local FLAGS: { { at: Vector2, out: number } } = {
	{ at = Vector2.new(-31.2, -12), out = -1 },
	{ at = Vector2.new(-31.2, 17.4), out = -1 },
	{ at = Vector2.new(31.2, -11.4), out = 1 },
	{ at = Vector2.new(29.4, 20.6), out = 1 },
}

-- Strings of little flags: along the left edge from post to post, and from a palm to the Punch-a-Pop sign.
type Stake = { at: Vector2, height: number }
local STAKES: { Stake } = {
	{ at = Vector2.new(-31.3, -10.6), height = 3.6 },
	{ at = Vector2.new(-31.5, -4.4), height = 3.2 },
	{ at = Vector2.new(-31.5, 3), height = 3.3 },
	{ at = Vector2.new(-31.4, 10.6), height = 3.2 },
}
local STAKE_FLAGS = 4
local STAKE_SAG = 0.7
local LINE_FROM = Vector3.new(-29, 7.3, -20.2)
local LINE_TO = Vector3.new(-24.6, 8.4, -20.8)
local LINE_FLAGS = 4
local LINE_SAG = 0.8

-- The glove on flags, shirts and the ring on the floor, and the smile of a dummy: made once, then copied.
local glove: PartOperation? = nil
local smile: PartOperation? = nil
local function gloveShape(): PartOperation
	local shape = glove or Emblem.make()
	glove = shape
	return shape
end
local function smileShape(): PartOperation
	local shape = smile or Figures.smile()
	smile = shape
	return shape
end

-- Builds the whole island's artwork into `parent`. Waits while Roblox works out its shapes, and shows everything at
-- once. Returns whether the sand and the field came out right, so the plain floor under them can be hidden.
function LobbyArt.build(parent: Instance, settings: Config.LobbySettings): boolean
	local folder = Instance.new("Folder")
	folder.Name = LobbyArt.FOLDER_NAME
	local waterTop = Config.arena.center.Y - Config.arena.heightAboveWater
	local function on(at: Vector2, height: number?): Vector3
		return settings.center + Vector3.new(at.X, height or 0, at.Y)
	end
	-- Every piece on its own: one that fails is logged, and the rest still comes.
	local function piece(work: () -> ()): boolean
		return Safely.run("LobbyArt", work)
	end

	local floorDrawn = piece(function()
		Island.sand(folder, settings)
		Island.field(folder, settings)
	end)
	piece(function()
		Island.foam(folder, Island.rocks(folder, settings), waterTop)
	end)
	piece(function()
		Island.spawnRing(folder, settings, gloveShape())
	end)
	piece(function()
		local plants = Plants.prepare()
		for _, palm in PALMS do
			plants.palm(folder, on(palm.at), palm.height, palm.lean, palm.turn, palm.size)
		end
		for _, tuft in TUFTS do
			plants.tuft(folder, on(tuft.at), tuft.size, tuft.turn, tuft.flowers or {} :: { Vector3 })
		end
	end)
	piece(function()
		for _, flag in FLAGS do
			Props.flag(folder, on(flag.at), flag.out, gloveShape())
		end
	end)
	piece(function()
		for index, stake in STAKES do
			Props.stake(folder, on(stake.at), on(stake.at, stake.height))
			local last = STAKES[index - 1]
			if last ~= nil then
				Props.bunting(folder, on(last.at, last.height), on(stake.at, stake.height), STAKE_SAG, STAKE_FLAGS)
			end
		end
		Props.bunting(folder, settings.center + LINE_FROM, settings.center + LINE_TO, LINE_SAG, LINE_FLAGS)
	end)

	folder.Parent = parent
	return floorDrawn
end

-- A pop for Punch-a-Pop, with its foot (its pivot) at `foot`.
LobbyArt.pop = Figures.pop

-- Dresses a dummy that Dummy.build made. Waits the first time, while its smile and the glove on its chest are made.
function LobbyArt.dressDummy(body: Model, golden: boolean)
	Figures.dressDummy(body, golden, gloveShape(), smileShape())
	-- (One that hops in front of a player's camera turns see-through on their screen.)
	Shapes.fadesInTheWay(body)
end

-- The sign that counts the punches on a training dummy: behind it, on the right of the player who punches it (see
-- TutorialView), turned to their camera.
function LobbyArt.counterSign(dummyFrame: CFrame, total: number): CounterSign
	return Props.counterSign(dummyFrame * CFrame.new(-3.3, 0, 2.1) * CFrame.Angles(0, math.rad(24), 0), total)
end

return LobbyArt
