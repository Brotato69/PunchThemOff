--!strict

-- The shop's pictures of its items: the game's own gloves and springs in 3D (see GloveRig), hit effects and comic words
-- as they burst on a hit (see BurstArt), and a splash of water, each in the item's own colours (see Catalogue). A card
-- shows a still picture, and the preview a small moving scene (see PreviewMotion). A scene makes its parts once and only
-- moves them after that.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local PreviewMotion = require(ReplicatedStorage.Shared.Game.PreviewMotion)
local BurstArt = require(script.Parent.Parent.BurstArt)
local GloveRig = require(script.Parent.Parent.Parent.Punch.GloveRig)
local Studio = require(script.Parent.Studio)

export type Scene = {
	-- What shows it. It fills its parent.
	view: GuiObject,
	-- Shows the moment this many seconds after the preview began.
	pose: (seconds: number) -> (),
}

-- What the player wears in a slot: a glove is previewed on their spring, a spring under their glove, and a comic word on
-- their hit effect.
export type Worn = (category: Catalogue.Category) -> string

local ItemScenes = {}

local WHITE = Color3.new(1, 1, 1)
local SAND, SAND_TOP = Color3.fromRGB(222, 180, 112), Color3.fromRGB(246, 214, 152)
local PLATE = Color3.fromRGB(58, 66, 88)
local SHADOW = Color3.fromRGB(20, 44, 73)
local WATER, WATER_RIM = Color3.fromRGB(34, 150, 214), Color3.fromRGB(120, 214, 240)
-- How long a spring is with its glove held still, in studs, as on a player (Config.glove and GloveRig).
local SPRING_HELD = 0.7
-- Where a preview's camera looks and from how far: at the whole scene; and in a picture this much wider than it is tall
-- (on a phone) closer by, at the glove or at the spring.
local WHOLE = { height = 1.9, distance = 10.8 }
local WIDE = 1.2
local CLOSE_GLOVE = { height = 2.95, distance = 7.9 }
local CLOSE_SPRING = { height = 1.55, distance = 8.8 }
-- How many sparks fly off a burst; and what a splash is made of: the tongues of water in its crown, the drops and bits
-- of spray it throws up, and the pieces of its ring of foam.
local SPARKS = 12
local CROWN = 12
local DROPS = 9
local SPRAY = 12
local FOAM = 18
-- How far a burst is tilted either way, in degrees.
local TILT = 9

local function lerp(from: number, to: number, share: number): number
	return from + (to - from) * share
end

-- A different number from 0 to 1 for each index, always the same ones.
local function spread(index: number): number
	return (index * 0.618) % 1
end

-- A square in the middle of its parent, as big as fits in it.
local function square(): Frame
	local frame = Instance.new("Frame")
	frame.Name = "Picture"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundTransparency = 1
	local shape = Instance.new("UIAspectRatioConstraint")
	shape.AspectRatio = 1
	shape.Parent = frame
	return frame
end

local function round(frame: Instance)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
end

-- A twinkle: a four-pointed sparkle at these shares of the picture.
local function twinkle(parent: Instance, x: number, y: number, size: number, color: Color3)
	for _, shares in { Vector2.new(size, size * 0.24), Vector2.new(size * 0.24, size) } do
		local ray = Instance.new("Frame")
		ray.Name = "Twinkle"
		ray.AnchorPoint = Vector2.new(0.5, 0.5)
		ray.Position = UDim2.fromScale(x, y)
		ray.Size = UDim2.fromScale(shares.X, shares.Y)
		ray.BackgroundColor3 = color
		ray.BorderSizePixel = 0
		ray.ZIndex = 9
		round(ray)
		ray.Parent = parent
	end
end

local function twinkles(parent: Instance, color: Color3)
	twinkle(parent, 0.88, 0.16, 0.17, color)
	twinkle(parent, 0.12, 0.24, 0.13, color)
	twinkle(parent, 0.93, 0.66, 0.1, color)
end

-- The colour of a flashy item's twinkles: its sparkles' colour, a little deeper so it shows on a light backdrop.
local function twinkleColor(color: Color3): Color3
	local hue, strength, light = color:ToHSV()
	return Color3.fromHSV(hue, math.min(1, strength + 0.3), light * 0.96)
end

-- The glove skin without its changing colours: a still picture shows its own colour.
local function calm(look: Catalogue.GloveLook): Catalogue.GloveLook
	local still = table.clone(look)
	still.rainbow = nil
	still.sparkles = nil
	return still
end

-- A soft shadow on the ground, around these shares of the picture.
local function ground(parent: Instance, x: number, y: number, wide: number)
	local shadow = Instance.new("Frame")
	shadow.Name = "Ground"
	shadow.AnchorPoint = Vector2.new(0.5, 0.5)
	shadow.Position = UDim2.fromScale(x, y)
	shadow.Size = UDim2.fromScale(wide, wide * 0.2)
	shadow.BackgroundColor3 = SHADOW
	shadow.BorderSizePixel = 0
	shadow.ZIndex = 0
	local fade = Instance.new("UIGradient")
	fade.Type = Enum.GradientType.Elliptical
	fade.Transparency = NumberSequence.new(0.5, 1)
	fade.Parent = shadow
	shadow.Parent = parent
end

-- The round sand stage a preview stands on. Its top is at height 0.
local function stage(view: Instance)
	Studio.piece(view, "Cylinder", Vector3.new(0.36, 3.1, 3.1), CFrame.new(0, -0.2, 0) * Studio.FLAT, SAND)
	Studio.piece(view, "Cylinder", Vector3.new(0.06, 2.92, 2.92), CFrame.new(0, -0.02, 0) * Studio.FLAT, SAND_TOP)
end

-- A glove on its spring on the stage, turning round. (The spring keeps its broad side to the camera: a zigzag is flat, and
-- would look like a stick from its side.) `extension` says how far out the glove stands at a moment, and `close` where a
-- wide picture looks.
local function standing(
	look: Catalogue.GloveLook,
	spring: Catalogue.SpringLook,
	extension: (seconds: number) -> number,
	close: { height: number, distance: number }
): Scene
	local picture = Studio.new(30)
	stage(picture.view)
	local coil = GloveRig.spring(picture.view, spring, true)
	local glove = GloveRig.glove(picture.view, look)
	return {
		view = picture.view,
		pose = function(seconds: number)
			local length = SPRING_HELD + extension(seconds)
			local turn = PreviewMotion.turn(seconds)
			coil.place(CFrame.Angles(0, math.rad(turn), 0) * Studio.UPRIGHT, length)
			glove.place(CFrame.new(0, length + GloveRig.SPRING_END, 0) * Studio.UPRIGHT)
			local size = picture.view.AbsoluteSize
			local camera = if size.X > WIDE * size.Y then close else WHOLE
			picture.aim(Vector3.new(0, camera.height, 0), camera.distance, 0.14 * camera.distance, turn)
		end,
	}
end

local function gloveStill(look: Catalogue.GloveLook): GuiObject
	local holder = square()
	local picture = Studio.new(25)
	GloveRig.glove(picture.view, calm(look)).place(Studio.UPRIGHT)
	picture.aim(Vector3.new(0.05, -0.28, 0), 7.1, 1.1, PreviewMotion.STILL_TURN, 17)
	ground(holder, 0.44, 0.93, 0.74)
	picture.view.Parent = holder
	if look.sparkles ~= nil then
		twinkles(holder, twinkleColor(look.sparkles))
	end
	return holder
end

local function springStill(look: Catalogue.SpringLook): GuiObject
	local holder = square()
	local picture = Studio.new(25)
	local length = SPRING_HELD + PreviewMotion.STILL_SPRING
	GloveRig.spring(picture.view, look, true).place(Studio.UPRIGHT, length)
	-- A plate at each end, to stand on.
	for _, height in { -0.06, length + 0.06 } do
		local at = CFrame.new(0, height, 0) * Studio.FLAT
		Studio.piece(picture.view, "Cylinder", Vector3.new(0.2, 1.7, 1.7), at, PLATE)
	end
	picture.aim(Vector3.new(0, length / 2 - 0.06, 0), 7.3, 2, 0, 12)
	ground(holder, 0.47, 0.93, 0.72)
	picture.view.Parent = holder
	return holder
end

-- A hit effect's burst: the ring that spreads out, the sparks that fly off, and the star, with room for a word on it.
type BurstScene = {
	view: Frame,
	star: Frame,
	show: (burst: PreviewMotion.Burst) -> (),
}

local function burstScene(look: Catalogue.HitLook, starShare: number): BurstScene
	local holder = square()
	local ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.BackgroundTransparency = 1
	round(ring)
	local line = Instance.new("UIStroke")
	line.Color = look.ring
	line.Parent = ring
	ring.Parent = holder

	local sparks: { Frame } = {}
	for index = 1, SPARKS do
		local spark = Instance.new("Frame")
		spark.Name = "Spark"
		spark.AnchorPoint = Vector2.new(0.5, 0.5)
		spark.BackgroundColor3 = if look.rainbow then Color3.fromHSV(index / SPARKS, 0.7, 1) else look.sparks
		spark.BorderSizePixel = 0
		round(spark)
		spark.Parent = holder
		table.insert(sparks, spark)
	end

	local star = Instance.new("Frame")
	star.Name = "Burst"
	star.AnchorPoint = Vector2.new(0.5, 0.5)
	star.Position = UDim2.fromScale(0.5, 0.5)
	star.BackgroundTransparency = 1
	star.ZIndex = 3
	BurstArt.star(look).Parent = star
	if look.glitter then
		twinkles(star, WHITE)
	end
	star.Parent = holder

	return {
		view = holder,
		star = star,
		show = function(burst: PreviewMotion.Burst)
			star.Size = UDim2.fromScale(starShare * burst.star, starShare * burst.star)
			star.Visible = burst.star > 0.02
			star.Rotation = TILT * (spread(burst.round + 1) * 2 - 1)
			local wide = lerp(starShare * 0.5, 0.86, burst.spread)
			ring.Size = UDim2.fromScale(wide, wide)
			ring.Visible = burst.left > 0.02
			line.Transparency = 1 - burst.left * 0.7
			line.Thickness = lerp(1, 4, burst.left)
			for index, spark in sparks do
				-- Long and short ones in turn, not quite evenly spread.
				local angle = (index + 0.5 * spread(index * 3)) * 2 * math.pi / SPARKS
				local long = if index % 2 == 0 then 0.13 else 0.07
				local out = lerp(starShare * 0.3, 0.5 - long / 2, burst.spread)
				spark.Position = UDim2.fromScale(0.5 + math.cos(angle) * out, 0.5 + math.sin(angle) * out)
				spark.Rotation = math.deg(angle)
				local size = lerp(0.35, 1, burst.left)
				spark.Size = UDim2.fromScale(long * size, 0.042 * size)
				spark.Visible = burst.left > 0.02
			end
		end,
	}
end

-- Writes a comic word across a star.
local function writeWord(scene: BurstScene, look: Catalogue.ComicLook, text: string, outline: number): TextLabel
	local word = BurstArt.word(text, look, outline)
	word.Size = UDim2.fromScale(1.3, 0.5)
	word.TextWrapped = true
	word.Parent = scene.star
	return word
end

local function comicWords(look: Catalogue.ComicLook): { string }
	return { look.light, look.medium, look.heavy }
end

-- A splash on a round bit of sea: a crown of water that rises and spreads round a column in the middle, drops and spray
-- thrown up from it, and a ring of foam that runs out over the water.
local function splashScene(look: Catalogue.SplashLook): { view: GuiObject, show: (splash: PreviewMotion.Splash) -> () }
	local holder = square()
	local picture = Studio.new(25)
	local view = picture.view
	Studio.piece(view, "Cylinder", Vector3.new(0.3, 4.9, 4.9), CFrame.new(0, -0.17, 0) * Studio.FLAT, WATER_RIM)
	Studio.piece(view, "Cylinder", Vector3.new(0.04, 4.6, 4.6), CFrame.new(0, 0, 0) * Studio.FLAT, WATER)
	-- (Where a part that is not to be seen goes: a part never gets a size of nothing.)
	local away = CFrame.new(0, 0, 1000)
	local function pieces(count: number, color: (index: number) -> Color3): { Part }
		local list: { Part } = {}
		for index = 1, count do
			table.insert(list, Studio.piece(view, "Oval", Vector3.one, away, color(index)))
		end
		return list
	end
	local function striped(index: number): Color3
		return if index % 2 == 0 then look.dropsFade else look.drops
	end
	local foam = pieces(FOAM, function()
		return look.foam
	end)
	local crown = pieces(CROWN, striped)
	local column = pieces(1, striped)[1]
	local drops = pieces(DROPS, striped)
	local spray = pieces(SPRAY, function()
		return look.spray
	end)
	picture.aim(Vector3.new(0, 0.92, 0), 10.4, 4.4, 0)
	view.Parent = holder
	if look.sparkles ~= nil then
		twinkles(holder, look.sparkles)
	end

	-- Throws drops up and out of the crown, each its own way.
	local function throw(list: { Part }, splash: PreviewMotion.Splash, slowest: number, fastest: number, wide: number)
		for index, drop in list do
			local size = wide * lerp(0.7, 1.15, spread(index * 7))
			local angle = (index + splash.round * 0.4) * 2 * math.pi * 0.382
			local up, out = lerp(slowest, fastest, spread(index)), lerp(1.1, 2.5, spread(index * 5))
			local far, height = PreviewMotion.drop(splash.into, up, out)
			drop.Size = Vector3.one * size * (if look.bubbles then 1.35 else 1)
			drop.Transparency = if look.bubbles then 0.26 else 0
			drop.CFrame = if height > size / 3
				then CFrame.new(math.cos(angle) * (0.4 + far), height, math.sin(angle) * (0.4 + far))
				else away
		end
	end

	return {
		view = holder,
		show = function(splash: PreviewMotion.Splash)
			local up = splash.column > 0.05
			local wide = lerp(0.4, 1.05, splash.ring)
			for index, tongue in crown do
				local high = 1.7 * splash.column * lerp(0.75, 1.1, spread(index * 4))
				tongue.Size = Vector3.new(0.58, math.max(0.1, high), 0.34)
				tongue.CFrame = if up
					then CFrame.Angles(0, index * 2 * math.pi / CROWN, 0) * CFrame.new(0, 0, wide) * CFrame.Angles(
						math.rad(24),
						0,
						0
					) * CFrame.new(0, high * 0.36, 0)
					else away
			end
			local high = 2.5 * splash.column
			column.Size = Vector3.new(0.72, math.max(0.1, high), 0.72)
			column.CFrame = if up then CFrame.new(0, high * 0.4, 0) else away
			local runs = lerp(0.7, 2.05, splash.ring)
			for index, bit in foam do
				local angle = index * 2 * math.pi / FOAM
				local size = splash.foam * lerp(0.36, 0.58, spread(index))
				bit.Size =
					Vector3.new(math.max(0.05, size * 1.3), math.max(0.05, size * 0.6), math.max(0.05, size * 1.3))
				bit.CFrame = if size > 0.06
					then CFrame.new(math.cos(angle) * runs, 0.05, math.sin(angle) * runs)
					else away
			end
			throw(drops, splash, 4.4, 5.9, 0.36)
			throw(spray, splash, 5.3, 6.8, 0.19)
		end,
	}
end

-- Whether an item is shown over the sea (the effects, which are bright) instead of in the studio (gloves and springs).
function ItemScenes.overSea(item: Catalogue.Item): boolean
	return item.category ~= "Glove" and item.category ~= "Spring"
end

-- A still picture of an item. It fills its parent.
function ItemScenes.still(item: Catalogue.Item): GuiObject
	if item.glove ~= nil then
		return gloveStill(item.glove)
	elseif item.spring ~= nil then
		return springStill(item.spring)
	elseif item.hit ~= nil then
		local scene = burstScene(item.hit, 0.74)
		scene.show(PreviewMotion.STILL_BURST)
		return scene.view
	elseif item.splash ~= nil then
		local scene = splashScene(item.splash)
		scene.show(PreviewMotion.STILL_SPLASH)
		return scene.view
	elseif item.comic ~= nil then
		-- The heavy word says best what a set is like, on the star everyone starts with.
		local scene = burstScene(Catalogue.hitLook(""), 0.74)
		writeWord(scene, item.comic, item.comic.heavy, 2.5)
		scene.show(PreviewMotion.STILL_BURST)
		return scene.view
	end
	return square()
end

-- A big picture of an item for the banner: a glove leans over on the player's spring, whose end is out of sight.
-- Anything else looks as it does on its card.
function ItemScenes.hero(item: Catalogue.Item, worn: Worn): GuiObject
	if item.glove == nil then
		return ItemScenes.still(item)
	end
	local holder = square()
	holder.Size = UDim2.fromScale(1.35, 1)
	local picture = Studio.new(25)
	local length = 2.1
	GloveRig.spring(picture.view, Catalogue.springLook(worn("Spring")), true).place(Studio.UPRIGHT, length)
	GloveRig.glove(picture.view, calm(item.glove))
		.place(CFrame.new(0, length + GloveRig.SPRING_END, 0) * Studio.UPRIGHT)
	picture.aim(Vector3.new(-0.1, 2.35, 0), 8.6, 1.2, PreviewMotion.STILL_TURN, 26)
	picture.view.Parent = holder
	if item.glove.sparkles ~= nil then
		twinkles(holder, WHITE)
	end
	return holder
end

-- A moving scene of an item, together with what the player wears.
function ItemScenes.moving(item: Catalogue.Item, worn: Worn): Scene
	if item.glove ~= nil then
		return standing(item.glove, Catalogue.springLook(worn("Spring")), PreviewMotion.glove, CLOSE_GLOVE)
	elseif item.spring ~= nil then
		return standing(Catalogue.gloveLook(worn("Glove")), item.spring, PreviewMotion.spring, CLOSE_SPRING)
	elseif item.hit ~= nil then
		local scene = burstScene(item.hit, 0.74)
		return {
			view = scene.view,
			pose = function(seconds: number)
				scene.show(PreviewMotion.burst(seconds))
			end,
		}
	elseif item.splash ~= nil then
		local scene = splashScene(item.splash)
		return {
			view = scene.view,
			pose = function(seconds: number)
				scene.show(PreviewMotion.splash(seconds))
			end,
		}
	elseif item.comic ~= nil then
		local words = comicWords(item.comic)
		local scene = burstScene(Catalogue.hitLook(worn("HitEffect")), 0.74)
		local label = writeWord(scene, item.comic, words[1], 2.5)
		return {
			view = scene.view,
			pose = function(seconds: number)
				local burst = PreviewMotion.burst(seconds)
				label.Text = words[PreviewMotion.word(burst)]
				scene.show(burst)
			end,
		}
	end
	return { view = square(), pose = function() end }
end

return ItemScenes
