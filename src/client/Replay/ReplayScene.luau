--!strict

-- What the knockout replay adds to the picture, drawn with plain parts because the picture has no water, sky, shadows or
-- sparks of its own: the sea with its waves, some clouds, the shadows under the players, the comic star behind the hit,
-- the streaks behind the player who flies off, and their splash. The star is in the puncher's hit effect and the splash in the
-- player's own splash effect. Everything is worked out from how long the film is under way, so it is the same every time.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Config = require(ReplicatedStorage.Shared.Config)

local ReplayScene = {}

export type Scene = {
	-- The shadow of one of the two players (1 or 2), who is here.
	shadow: (index: number, at: Vector3) -> (),
	-- The star of the hit at `at`, `size` studs across, for a camera that looks from `eye`. A size of 0: none.
	star: (at: Vector3, size: number, eye: CFrame) -> (),
	-- The streaks behind somebody at `at` who flies with this velocity (in studs a second), `strength` from 0 to 1.
	streaks: (at: Vector3, velocity: Vector3, strength: number) -> (),
	-- The splash at `at`, this long after the player went in, in seconds of the film.
	splash: (at: Vector3, since: number) -> (),
}

-- The colour of the sea as it shows in the picture, and of the stripes that are its waves.
ReplayScene.SEA = Color3.fromRGB(100, 206, 230)
local WAVE = Color3.fromRGB(176, 238, 248)
-- The light in the picture makes colours brighter. What has to show in its own colour is painted this much darker (red,
-- green and blue): the sea, which lies in the light from above, and the star, which stands.
local LYING = Color3.new(0.76, 0.82, 0.86)
local STANDING = Color3.new(0.96, 0.96, 0.96)
-- How many waves there are, how far from the middle of the fall, and how long they are, in studs.
local WAVES = 54
local WAVES_WITHIN = 75
local WAVE_LENGTH = 4.5
-- The clouds: how many, how far away the nearest and the furthest are and how high the lowest and the highest, in studs.
local CLOUDS = 9
local CLOUDS_FROM, CLOUDS_TO = 230, 380
local CLOUDS_LOW, CLOUDS_HIGH = 26, 92
-- A cloud right behind the head of a player looks like a hat. So the ones within this many degrees of where the camera
-- looks at the punch are above their heads: at least this high for every stud they are away.
local CLOUDS_ASIDE, CLOUDS_ABOVE = 40, 0.3
-- The angle that spreads any number of things evenly around a point.
local GOLDEN = math.pi * (3 - math.sqrt(5))
-- How far above a surface its shadow, foam and waves lie, so they do not flicker through it.
local LIFT = 0.06
local SHADOW_STUDS = 3.4
local STREAKS = 7
-- The splash: how many drops it throws up, how many leaves its crown has and how many balls of foam there are around it,
-- and how long it rises, in seconds of the film.
local DROPS = 34
local LEAVES = 26
local FOAM_BALLS = 24
local RISE_SECONDS = 0.5

local function newPart(parent: Instance, name: string, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Color = color
	part.Transparency = 1
	part.Parent = parent
	return part
end

-- A part that is round in every direction, however long, wide or high it is.
local function newOval(parent: Instance, name: string, color: Color3): Part
	local part = newPart(parent, name, color)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

-- A flat round disc, lying down.
local function newDisc(parent: Instance, name: string, color: Color3): Part
	local part = newPart(parent, name, color)
	part.Shape = Enum.PartType.Cylinder
	return part
end

local function layDisc(disc: Part, at: Vector3, across: number, thickness: number)
	disc.Size = Vector3.new(thickness, across, across)
	disc.CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2)
end

local function painted(color: Color3, light: Color3): Color3
	return Color3.new(color.R * light.R, color.G * light.G, color.B * light.B)
end

-- Fast at first, then slower: 0 to 1.
local function easeOut(share: number): number
	return 1 - (1 - math.clamp(share, 0, 1)) ^ 3
end

-- Draws all of it into `world`. `middle` is a point about halfway the fall, and `view` is the way the camera looks at the
-- punch.
function ReplayScene.new(
	world: WorldModel,
	middle: Vector3,
	view: Vector3,
	hit: Catalogue.HitLook,
	splashLook: Catalogue.SplashLook
): Scene
	local arena = Config.arena
	local effects = Config.effects
	local waterTop = arena.center.Y - arena.heightAboveWater

	local sea = newPart(world, "Sea", painted(ReplayScene.SEA, LYING))
	sea.Size = Vector3.new(arena.waterRadius * 2, 1, arena.waterRadius * 2)
	sea.CFrame = CFrame.new(arena.center.X, waterTop - 0.5, arena.center.Z)
	sea.Transparency = 0
	for index = 1, WAVES do
		local wave = newOval(world, "Wave", WAVE)
		local angle, from = index * GOLDEN, WAVES_WITHIN * math.sqrt(index / WAVES)
		local at =
			Vector3.new(middle.X + math.cos(angle) * from, waterTop + LIFT / 2, middle.Z + math.sin(angle) * from)
		wave.Size = Vector3.new(WAVE_LENGTH * (0.7 + index % 5 * 0.2), 0.12, 0.42)
		wave.CFrame = CFrame.new(at) * CFrame.Angles(0, 0.5 + math.sin(index * 1.7) * 0.35, 0)
		wave.Transparency = 0.25 + index % 3 * 0.12
	end

	local ahead = Vector3.new(view.X, 0, view.Z).Unit
	for index = 1, CLOUDS do
		local angle = index * GOLDEN
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local from = CLOUDS_FROM + (CLOUDS_TO - CLOUDS_FROM) * (index * 5 % CLOUDS) / CLOUDS
		local high = CLOUDS_LOW + (CLOUDS_HIGH - CLOUDS_LOW) * (index * 4 % CLOUDS) / CLOUDS
		if out:Dot(ahead) > math.cos(math.rad(CLOUDS_ASIDE)) then
			high = math.max(high, from * CLOUDS_ABOVE)
		end
		local place = CFrame.new(middle.X + out.X * from, waterTop + high, middle.Z + out.Z * from)
			* CFrame.Angles(0, -angle, 0)
		local size = 0.8 + index % 3 * 0.35
		for puff = -1, 1 do
			local cloud = newOval(world, "Cloud", Color3.new(1, 1, 1))
			local big = if puff == 0 then 1 else 0.62
			cloud.Size = Vector3.new(16, 21 * big, 32 * big) * size
			cloud.CFrame = place * CFrame.new(0, (big - 1) * 7 * size, puff * 18 * size)
			cloud.Transparency = 0.15
		end
	end

	local below = RaycastParams.new()
	below.FilterType = Enum.RaycastFilterType.Exclude
	local shadows = { newDisc(world, "Shadow", Color3.new(0, 0, 0)), newDisc(world, "Shadow", Color3.new(0, 0, 0)) }

	-- The star is made as the one in the match is (see BurstArt): squares on top of each other, turned a little each.
	local squares: { { part: Part, size: number, turn: number, front: number } } = {}
	local count = math.max(2, math.floor(hit.points / 4))
	local step = math.pi / 2 / count
	for index = 0, count - 1 do
		local fill = if hit.rainbow then Color3.fromHSV(index / count, 0.75, 1) else hit.fill
		for layer, look in
			{ { size = 0.72, color = hit.edge }, { size = 0.62, color = fill }, { size = 0.34, color = hit.core } }
		do
			local part = newPart(world, "Star", painted(look.color, STANDING))
			table.insert(squares, {
				part = part,
				size = look.size,
				turn = index * step + (if layer == 3 then step / 2 else 0),
				front = layer * 0.05 + index * 0.01,
			})
		end
	end

	local streaks: { Part } = {}
	for _ = 1, STREAKS do
		local streak = newOval(world, "Streak", Color3.new(1, 1, 1))
		streak.Material = Enum.Material.Neon
		table.insert(streaks, streak)
	end

	local seaColor = painted(ReplayScene.SEA, LYING)
	local foam, hole = newDisc(world, "Foam", splashLook.foam), newDisc(world, "FoamHole", seaColor)
	local ripple, inside = newDisc(world, "Ripple", splashLook.foam), newDisc(world, "RippleHole", seaColor)
	local balls: { Part } = {}
	for _ = 1, FOAM_BALLS do
		table.insert(balls, newOval(world, "FoamBall", splashLook.foam))
	end
	local column = newOval(world, "Column", splashLook.spray)
	local leaves: { Part } = {}
	for index = 1, LEAVES do
		table.insert(leaves, newOval(world, "Leaf", if index % 2 == 0 then splashLook.drops else splashLook.spray))
	end
	local drops: { Part } = {}
	for index = 1, DROPS do
		local color = if index % 5 == 0 and splashLook.sparkles ~= nil
			then splashLook.sparkles
			elseif index % 2 == 0 then splashLook.drops
			else splashLook.dropsFade
		table.insert(drops, newOval(world, "Drop", color))
	end

	return {
		shadow = function(index: number, at: Vector3)
			local shadow = shadows[index]
			local surface = world:Raycast(at, Vector3.yAxis * -60, below)
			local floor = if surface ~= nil then surface.Position.Y else waterTop
			local height = at.Y - floor
			-- The higher up, the wider and fainter.
			shadow.Transparency = if height < 0 then 1 else math.clamp(0.62 + height * 0.025, 0, 0.9)
			layDisc(shadow, Vector3.new(at.X, floor + LIFT, at.Z), SHADOW_STUDS + math.max(height, 0) * 0.12, LIFT)
		end,

		star = function(at: Vector3, size: number, eye: CFrame)
			-- It hangs a little behind the hit, so the glove and the players are in front of it.
			local away = (at - eye.Position).Unit
			local frame = eye.Rotation + (at + away * 2.2)
			for _, square in squares do
				square.part.Transparency = if size > 0 then 0 else 1
				local side = math.max(square.size * size, 0.05)
				square.part.Size = Vector3.new(side, side, 0.05)
				square.part.CFrame = frame * CFrame.new(0, 0, square.front) * CFrame.Angles(0, 0, square.turn)
			end
		end,

		streaks = function(at: Vector3, velocity: Vector3, strength: number)
			local speed = velocity.Magnitude
			if strength <= 0 or speed < 1 then
				for _, streak in streaks do
					streak.Transparency = 1
				end
				return
			end
			local frame = CFrame.lookAt(at, at + velocity)
			for index, streak in streaks do
				local angle = index * GOLDEN
				local from = 0.5 + 1.3 * math.sqrt(index / STREAKS)
				local length = math.clamp(speed * 0.09, 1.5, 7) * (0.6 + index % 3 * 0.25)
				streak.Transparency = 1 - 0.6 * strength
				streak.Size = Vector3.new(0.13, 0.13, length)
				streak.CFrame = frame
					* CFrame.new(math.cos(angle) * from, math.sin(angle) * from, 1.2 + index % 2 * 0.8 + length / 2)
			end
		end,

		splash = function(at: Vector3, since: number)
			local on = since > 0
			local seconds = math.max(since, 0)
			local surface = Vector3.new(at.X, waterTop + LIFT, at.Z)
			local fade = math.clamp(seconds / effects.splashSeconds, 0, 1)

			-- Two rings of foam that spread over the water.
			local wide = 2 + (effects.splashRingStuds - 2) * easeOut(seconds / 0.9)
			foam.Transparency = if on then 0.1 + 0.6 * fade else 1
			hole.Transparency = if on then 0 else 1
			layDisc(foam, surface, wide, LIFT)
			layDisc(hole, surface + Vector3.yAxis * LIFT, wide * (0.35 + 0.5 * easeOut(seconds / 0.8)), LIFT)
			local next = easeOut((seconds - 0.16) / 0.9)
			ripple.Transparency = if next > 0 then 0.25 + 0.6 * fade else 1
			inside.Transparency = if next > 0 then 0 else 1
			layDisc(ripple, surface + Vector3.yAxis * LIFT * 2, 1 + effects.splashRingStuds * 0.62 * next, LIFT)
			layDisc(inside, surface + Vector3.yAxis * LIFT * 3, (1 + effects.splashRingStuds * 0.62 * next) * 0.8, LIFT)

			-- A crown of water that opens, in two rows (the inner one stands higher and straighter), with foam around its
			-- foot and a column shooting up from its middle.
			local rise = easeOut(seconds / RISE_SECONDS)
			local open = easeOut(seconds / 0.8)
			for index, leaf in leaves do
				local isInner = index % 2 == 0
				local angle = index * 2 * math.pi / LEAVES
				local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
				local tall = (if isInner then 4.8 else 3) + (index * 5 % 4) * 0.7
				tall *= rise * (1 - 0.3 * fade)
				local lean = (if isInner then 0.12 else 0.42) + 0.42 * easeOut(seconds / 1.1)
				local foot = surface + out * ((if isInner then 0.6 else 1.1) + (if isInner then 1.3 else 2) * open)
				local up = (Vector3.yAxis * math.cos(lean) + out * math.sin(lean)).Unit
				leaf.Transparency = if on then 0.05 + 0.45 * fade else 1
				leaf.Size = Vector3.new(0.8 + index % 3 * 0.25 + 0.4 * open, 0.55, math.max(tall, 0.1))
				leaf.CFrame = CFrame.lookAt(foot + up * tall * 0.36, foot + up * tall, out)
			end
			for index, ball in balls do
				local angle = index * GOLDEN
				local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
				local size = (0.9 + index % 4 * 0.32) * math.clamp(seconds / 0.12, 0, 1) * (1 - 0.55 * fade)
				ball.Transparency = if on then 0.05 + 0.5 * fade else 1
				ball.Size = Vector3.one * math.max(size, 0.05)
				ball.CFrame =
					CFrame.new(surface + out * (1 + index % 4 * 0.35 + 2.6 * open) + Vector3.yAxis * size * 0.15)
			end
			local jet = easeOut((seconds - 0.08) / RISE_SECONDS)
			local height = effects.splashHeight * 0.85 * jet
			column.Transparency = if jet > 0 then 0.05 + 0.4 * fade else 1
			column.Size = Vector3.new(2.6 - 1.2 * jet, math.max(height, 0.1), 2.6 - 1.2 * jet)
			column.CFrame = CFrame.new(surface + Vector3.yAxis * height * 0.42)

			-- Drops thrown up and out, that slow down at the top and start to fall.
			for index, drop in drops do
				local angle = index * GOLDEN
				local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
				local strong = 0.55 + (index * 7 % 10) / 10 * 0.45
				local up = (4 * seconds - 2.6 * seconds * seconds) / 1.54 * effects.splashHeight * strong
				local size = (0.32 + index % 4 * 0.13) * (1 - 0.4 * fade)
				drop.Transparency = if on and up > -0.3 then 0.05 + 0.35 * fade else 1
				drop.Size = Vector3.new(size, size * 1.25, size)
				drop.CFrame = CFrame.new(
					surface + out * (0.6 + (1.5 + 6 * (1 - strong) + index % 3) * seconds) + Vector3.yAxis * up
				)
			end
		end,
	}
end

return ReplayScene
