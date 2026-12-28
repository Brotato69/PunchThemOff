--!strict

-- Builds the arena in the world: the octagon platform of tiles (shape from ArenaLayout), the posts under it, the start
-- spot markers and the water around it. Each tile is its own model, so tiles can be taken away one by one (the falling
-- tiles, see TileFall) without the match code knowing anything about how they are built.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ArenaLayout = require(ReplicatedStorage.Shared.Game.ArenaLayout)
local Config = require(ReplicatedStorage.Shared.Config)
local TileSchedule = require(ReplicatedStorage.Shared.Game.TileSchedule)

local Arena = {}

export type Arena = {
	-- The model holding the whole platform.
	model: Model,
	-- How high the top of the platform and the surface of the water are.
	platformTop: number,
	waterTop: number,
	-- How many start spots there are.
	spotCount: number,
	-- Where a character's body (HumanoidRootPart) goes to stand on start spot `index`, facing the middle, given the
	-- character's hip height and the height of its body part.
	standOn: (index: number, hipHeight: number, rootHeight: number) -> CFrame,
	-- The tile with this name ("R1S3"), if it is still there.
	tile: (id: string) -> Model?,
	-- The names of all tiles still standing.
	tileIds: () -> { string },
	-- Marks a tile as about to fall at server time `dropsAt` (workspace:GetServerTimeNow()). Every screen makes it flash
	-- and shake until then (the client's TileWarnings).
	warnTile: (id: string, dropsAt: number) -> (),
	-- Drops a tile: from this moment it holds nobody up, every screen lets it sink into the water, and it is gone a moment
	-- later (Config.tiles.fallSeconds).
	dropTile: (id: string) -> (),
	-- Takes the warning off every tile that has not dropped (the fight ended before they fell).
	calmTiles: () -> (),
	-- Takes a tile away at once, without a warning or a fall.
	removeTile: (id: string) -> (),
	-- Puts every tile back.
	rebuild: () -> (),
	destroy: () -> (),
}

-- The look: sunny, chunky and tropical. Rings go from a coral rim to light sand in the middle; neighbouring tiles
-- alternate between a lighter and a darker shade, so every tile can be told apart.
local RING_COLORS: { { Color3 } } = {
	{ Color3.fromRGB(255, 127, 96), Color3.fromRGB(240, 108, 80) },
	{ Color3.fromRGB(240, 200, 140), Color3.fromRGB(226, 184, 122) },
	{ Color3.fromRGB(255, 226, 168), Color3.fromRGB(244, 212, 150) },
}
local POST_COLOR = Color3.fromRGB(120, 84, 56)
local SPOT_COLOR = Color3.fromRGB(255, 255, 255)
local WATER_COLOR = Color3.fromRGB(0, 146, 196)
-- How deep the sand floor under the water is.
local SEABED_THICKNESS = 8

local function shapeOf(settings: Config.ArenaSettings): ArenaLayout.Shape
	return { across = settings.across, rings = settings.rings, thickness = settings.tileThickness }
end

local function ringColor(ring: number, side: number): Color3
	local shades = RING_COLORS[math.min(ring, #RING_COLORS)]
	return shades[(side % 2) + 1]
end

local function makePart(kind: ArenaLayout.PieceKind): BasePart
	local part: BasePart = if kind == "Wedge" then Instance.new("WedgePart") else Instance.new("Part")
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

local function buildTile(tile: ArenaLayout.Tile, origin: CFrame, thickness: number): Model
	local model = Instance.new("Model")
	model.Name = tile.id
	model:SetAttribute("Ring", tile.ring)
	model:SetAttribute("Side", tile.side)
	for index, piece in tile.pieces do
		local part = makePart(piece.kind)
		part.Name = if piece.kind == "Block" then "Block" else `Wedge{index}`
		part.Size = piece.size
		part.CFrame = origin * piece.cframe
		part.Color = ringColor(tile.ring, tile.side)
		part.Material = Enum.Material.WoodPlanks
		part.Parent = model
	end
	-- A tile's middle, for whatever needs to point at it (a warning flash, a sound).
	local middle = Instance.new("Attachment")
	middle.Name = "Middle"
	local anchor = model:FindFirstChildWhichIsA("BasePart")
	if anchor ~= nil then
		middle.Parent = anchor
		middle.WorldPosition = (origin * CFrame.new(tile.center)).Position + Vector3.new(0, thickness / 2, 0)
	end
	return model
end

-- A flat, round marker on a start spot. It does not collide, so nobody trips over it.
local function buildSpotMarker(spot: ArenaLayout.StartSpot, top: CFrame): BasePart
	local marker = Instance.new("Part")
	marker.Name = `StartSpot{spot.index}`
	marker.Shape = Enum.PartType.Cylinder
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanQuery = false
	marker.CanTouch = false
	marker.Size = Vector3.new(0.2, 5, 5)
	marker.CFrame = top * CFrame.new(spot.position + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90))
	marker.Color = SPOT_COLOR
	marker.Material = Enum.Material.SmoothPlastic
	marker.Transparency = 0.25
	return marker
end

-- The posts the platform stands on, under its corners and its middle. They are only scenery: nothing touches them,
-- so nobody can land on one and survive a fall.
local function buildPosts(settings: Config.ArenaSettings, bottom: number, seabed: number): Folder
	local folder = Instance.new("Folder")
	folder.Name = "Posts"
	local corner = (settings.across / 2) / math.cos(math.rad(22.5)) - 2.5
	local spots = { Vector3.zero }
	for side = 1, 8 do
		local angle = (side - 0.5) * (math.pi / 4)
		table.insert(spots, Vector3.new(math.cos(angle) * corner, 0, math.sin(angle) * corner))
	end
	local height = bottom - seabed
	for index, spot in spots do
		local post = Instance.new("Part")
		post.Name = `Post{index}`
		post.Shape = Enum.PartType.Cylinder
		post.Anchored = true
		post.CanCollide = false
		post.CanQuery = false
		post.CanTouch = false
		post.Size = Vector3.new(height, 2.5, 2.5)
		post.CFrame = CFrame.new(settings.center.X + spot.X, seabed + height / 2, settings.center.Z + spot.Z)
			* CFrame.Angles(0, 0, math.rad(90))
		post.Color = POST_COLOR
		post.Material = Enum.Material.Wood
		post.Parent = folder
	end
	return folder
end

local function fillWater(settings: Config.ArenaSettings, waterTop: number)
	local terrain = Workspace.Terrain
	terrain.WaterColor = WATER_COLOR
	-- (Water that mirrors the sky looks grey from above. This is the bright turquoise of the owner's lobby picture.)
	terrain.WaterTransparency = 0.3
	terrain.WaterReflectance = 0
	terrain.WaterWaveSize = 0.15
	terrain.WaterWaveSpeed = 8
	local width = settings.waterRadius * 2
	local middle = Vector3.new(settings.center.X, 0, settings.center.Z)
	terrain:FillBlock(
		CFrame.new(middle + Vector3.new(0, waterTop - settings.waterDepth / 2, 0)),
		Vector3.new(width, settings.waterDepth, width),
		Enum.Material.Water
	)
	local seabedTop = waterTop - settings.waterDepth
	terrain:FillBlock(
		CFrame.new(middle + Vector3.new(0, seabedTop - SEABED_THICKNESS / 2, 0)),
		Vector3.new(width, SEABED_THICKNESS, width),
		Enum.Material.Sand
	)
end

-- Builds every tile (with the start spot markers on the outer ring) into `folder`, and returns them by name.
local function addTiles(options: Config.ArenaSettings, folder: Instance): { [string]: Model }
	local shape = shapeOf(options)
	-- Pieces are laid out around the middle of the tiles' thickness.
	local origin = CFrame.new(options.center - Vector3.new(0, options.tileThickness / 2, 0))
	local top = CFrame.new(options.center)
	local spotOnTile: { [number]: ArenaLayout.StartSpot } = {}
	for _, spot in ArenaLayout.startSpots(shape, options.startSpotInset) do
		spotOnTile[spot.index] = spot
	end
	local tiles: { [string]: Model } = {}
	for _, tile in ArenaLayout.tiles(shape) do
		local tileModel = buildTile(tile, origin, options.tileThickness)
		-- The start spot markers sit on the outer ring's tiles, so they go away with their tile.
		local spot = if tile.ring == 1 then spotOnTile[tile.side] else nil
		if spot ~= nil then
			buildSpotMarker(spot, top).Parent = tileModel
		end
		tileModel.Parent = folder
		tiles[tile.id] = tileModel
	end
	return tiles
end

-- A copy of the arena to look at while editing in Studio (scripts/preview.sh saves it into the place). It has the
-- platform, the posts and a flat, see-through stand-in for the water. The real arena replaces it when the game starts.
function Arena.preview(settings: Config.ArenaSettings?): Model
	local options = settings or Config.arena
	local waterTop = options.center.Y - options.heightAboveWater
	local model = Instance.new("Model")
	model.Name = "ArenaPreview"
	local tilesFolder = Instance.new("Folder")
	tilesFolder.Name = "Tiles"
	tilesFolder.Parent = model
	addTiles(options, tilesFolder)
	buildPosts(options, options.center.Y - options.tileThickness, waterTop - options.waterDepth).Parent = model
	local water = Instance.new("Part")
	water.Name = "Water"
	water.Anchored = true
	water.CanCollide = false
	water.CanQuery = false
	water.CanTouch = false
	water.Size = Vector3.new(400, 1, 400)
	water.CFrame = CFrame.new(options.center.X, waterTop - 0.5, options.center.Z)
	water.Color = WATER_COLOR
	water.Material = Enum.Material.SmoothPlastic
	water.Transparency = 0.5
	water.Parent = model
	return model
end

-- Builds the arena from `settings` (Config.arena unless given) and puts it in the world.
function Arena.build(settings: Config.ArenaSettings?): Arena
	local options = settings or Config.arena
	local shape = shapeOf(options)
	local platformTop = options.center.Y
	local waterTop = platformTop - options.heightAboveWater
	local top = CFrame.new(options.center)
	local spots = ArenaLayout.startSpots(shape, options.startSpotInset)

	local model = Instance.new("Model")
	model.Name = "Arena"
	local tilesFolder = Instance.new("Folder")
	tilesFolder.Name = "Tiles"
	tilesFolder.Parent = model
	buildPosts(options, platformTop - options.tileThickness, waterTop - options.waterDepth).Parent = model

	local tiles: { [string]: Model } = {}
	-- Tiles that dropped and are sinking out of sight.
	local sinking: { [Model]: boolean } = {}

	local function clearTiles()
		for _, tileModel in tiles do
			tileModel:Destroy()
		end
		table.clear(tiles)
		for tileModel in sinking do
			tileModel:Destroy()
		end
		table.clear(sinking)
	end

	local function placeTiles()
		clearTiles()
		tiles = addTiles(options, tilesFolder)
	end

	placeTiles()
	fillWater(options, waterTop)
	model.Parent = Workspace

	local arena: Arena = {
		model = model,
		platformTop = platformTop,
		waterTop = waterTop,
		spotCount = #spots,
		standOn = function(index: number, hipHeight: number, rootHeight: number): CFrame
			local spot = spots[index]
			assert(spot ~= nil, `there is no start spot {index}`)
			return top * spot.cframe + Vector3.new(0, hipHeight + rootHeight / 2 + 0.1, 0)
		end,
		tile = function(id: string): Model?
			return tiles[id]
		end,
		tileIds = function(): { string }
			local ids: { string } = {}
			for id in tiles do
				table.insert(ids, id)
			end
			table.sort(ids)
			return ids
		end,
		warnTile = function(id: string, dropsAt: number)
			local tileModel: Model? = tiles[id]
			if tileModel ~= nil then
				tileModel:SetAttribute(TileSchedule.FALLS_AT_ATTRIBUTE, dropsAt)
			end
		end,
		dropTile = function(id: string)
			local tileModel: Model? = tiles[id]
			if tileModel == nil then
				return
			end
			for _, part in tileModel:GetDescendants() do
				if part:IsA("BasePart") then
					part.CanCollide = false
					part.CanQuery = false
					part.CanTouch = false
				end
			end
			tileModel:SetAttribute(TileSchedule.FALLS_AT_ATTRIBUTE, nil)
			tileModel:SetAttribute(TileSchedule.DROPPED_ATTRIBUTE, Workspace:GetServerTimeNow())
			-- (Only now is it one of the fallen: if anything above failed, it is still a tile, and can be taken away.)
			tiles[id] = nil
			sinking[tileModel] = true
			-- A little longer than the screens take to sink it, so none of them sees it vanish halfway.
			task.delay(Config.tiles.fallSeconds + 0.5, function()
				if sinking[tileModel] then
					sinking[tileModel] = nil
					tileModel:Destroy()
				end
			end)
		end,
		calmTiles = function()
			for _, tileModel in tiles do
				tileModel:SetAttribute(TileSchedule.FALLS_AT_ATTRIBUTE, nil)
			end
		end,
		removeTile = function(id: string)
			local tileModel: Model? = tiles[id]
			if tileModel ~= nil then
				tiles[id] = nil
				tileModel:Destroy()
			end
		end,
		rebuild = placeTiles,
		destroy = function()
			clearTiles()
			model:Destroy()
		end,
	}
	return arena
end

return Arena
