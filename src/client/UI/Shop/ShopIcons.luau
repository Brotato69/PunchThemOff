--!strict

-- The little pictures on the shop's tabs, drawn with plain shapes: a calendar for this week's picks, the classic glove, a
-- spring, a burst, drops of water, a comic word, and Roblox's own Robux sign. Each fills a square `pixels` across.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local ShopText = require(ReplicatedStorage.Shared.Game.ShopText)
local Vide = require(ReplicatedStorage.Packages.Vide)
local BurstArt = require(script.Parent.Parent.BurstArt)
local ItemArt = require(script.Parent.Parent.ItemArt)
local ShopStyle = require(script.Parent.ShopStyle)

local create = Vide.create

local ShopIcons = {}

local LINE = Color3.fromRGB(16, 32, 54)
local STEEL = Color3.fromRGB(112, 126, 148)
local WATER, WATER_LIGHT = Color3.fromRGB(28, 134, 232), Color3.fromRGB(150, 216, 255)
local BUBBLE: Catalogue.HitLook = {
	points = 12,
	edge = LINE,
	fill = ShopStyle.WHITE,
	core = ShopStyle.WHITE,
	ring = ShopStyle.WHITE,
	sparks = ShopStyle.WHITE,
}
local WORD: Catalogue.ComicLook = {
	light = "POW!",
	medium = "POW!",
	heavy = "POW!",
	color = Color3.fromRGB(232, 52, 46),
	outline = LINE,
}

-- A shape in a picture: its middle and size are shares of the picture's size, and `round` of its own.
local function shape(
	name: string,
	x: number,
	y: number,
	wide: number,
	high: number,
	color: Color3,
	round: number
): Frame
	return create("Frame")({
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(x, y),
		Size = UDim2.fromScale(wide, high),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		create("UICorner")({ CornerRadius = UDim.new(round, 0) }),
	}) :: Frame
end

local function calendar(): { Instance }
	local page = shape("Page", 0.5, 0.54, 0.82, 0.76, ShopStyle.WHITE, 0.16)
	ShopStyle.edge(LINE, 2).Parent = page
	local top = shape("Top", 0.5, 0.26, 0.82, 0.2, ShopStyle.CORAL, 0.4)
	ShopStyle.edge(LINE, 2).Parent = top
	local parts: { Instance } = { page, top }
	for _, x in { 0.3, 0.7 } do
		table.insert(parts, shape("Ring", x, 0.16, 0.08, 0.2, LINE, 0.5))
	end
	for row = 0, 1 do
		for column = 0, 2 do
			local color = if row == 0 and column == 1 then ShopStyle.CORAL else ShopStyle.TURQUOISE
			table.insert(parts, shape("Day", 0.29 + column * 0.21, 0.53 + row * 0.2, 0.13, 0.13, color, 0.3))
		end
	end
	return parts
end

local function spring(): { Instance }
	local parts: { Instance } = {}
	for index = 0, 3 do
		local ring = shape("Ring", 0.5, 0.2 + index * 0.2, 0.62, 0.22, STEEL, 0.5)
		ring.BackgroundTransparency = 1
		ring.Rotation = -14
		ShopStyle.edge(STEEL, 4).Parent = ring
		table.insert(parts, ring)
	end
	return parts
end

-- Drops of water: each a ball with a point on top.
local function drops(): { Instance }
	local parts: { Instance } = {}
	for _, drop in { { 0.52, 0.62, 0.44 }, { 0.17, 0.42, 0.24 }, { 0.84, 0.36, 0.27 } } do
		local x, y, size = drop[1], drop[2], drop[3]
		local point = shape("Point", x, y - size * 0.38, size * 0.7, size * 0.7, WATER, 0.12)
		point.Rotation = 45
		table.insert(parts, point)
		table.insert(parts, shape("Drop", x, y, size, size, WATER, 0.5))
		table.insert(parts, shape("Shine", x - size * 0.16, y - size * 0.02, size * 0.2, size * 0.34, WATER_LIGHT, 0.5))
	end
	return parts
end

-- The picture of a tab: "Picks", "Robux" or a category.
function ShopIcons.tab(tab: string, pixels: number): Instance
	local content: { Instance } = {}
	if tab == "Picks" then
		content = calendar()
	elseif tab == "Glove" or tab == "Cosmetics" then
		content = { ItemArt.draw(Catalogue.item(Catalogue.default("Glove")), pixels) }
	elseif tab == "Spring" then
		content = spring()
	elseif tab == "HitEffect" then
		content = { BurstArt.star(Catalogue.hitLook("")) }
	elseif tab == "Splash" then
		content = drops()
	elseif tab == "ComicText" then
		local star = BurstArt.star(BUBBLE)
		local word = BurstArt.word(WORD.light, WORD, 1)
		word.Rotation = -8
		word.Parent = star
		content = { star }
	elseif tab == "Robux" then
		content = {
			ShopStyle.text({
				Name = "Robux",
				Size = UDim2.fromScale(1, 1),
				Text = ShopText.ROBUX,
			}),
		}
	end
	return create("Frame")({
		Name = "Icon",
		Size = UDim2.fromOffset(pixels, pixels),
		BackgroundTransparency = 1,
		content,
	})
end

-- A clock face, for how long the coin boost lasts.
function ShopIcons.clock(pixels: number, props: { [any]: any }): Instance
	props.Name = "Clock"
	props.Size = UDim2.fromOffset(pixels, pixels)
	props.BackgroundTransparency = 1
	local face = shape("Face", 0.5, 0.54, 0.8, 0.8, ShopStyle.WHITE, 0.5)
	ShopStyle.edge(ShopStyle.NAVY, math.max(2, pixels / 11)).Parent = face
	table.insert(props, face)
	table.insert(props, shape("Knob", 0.5, 0.06, 0.22, 0.12, ShopStyle.NAVY, 0.3))
	table.insert(props, shape("Minutes", 0.5, 0.42, 0.09, 0.32, ShopStyle.NAVY, 0.5))
	table.insert(props, shape("Hours", 0.6, 0.55, 0.26, 0.09, ShopStyle.NAVY, 0.5))
	return create("Frame")(props)
end

return ShopIcons
