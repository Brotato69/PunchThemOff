--!strict

-- The small pictures on the cards of the coin shop and the Locker. Each cosmetic is drawn with plain shapes in its own
-- colours (see Catalogue), so a new item needs no picture made for it: a glove with its thumb and cuff (with sparkles,
-- a glow or every colour for the flashier ones), a spring's zigzag or coil in its colours, a hit effect's star, a
-- splash, a comic text set's word, a title on a name tag, and an empty circle for an empty slot. A picture fills its
-- parent, which should be square.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Vide = require(ReplicatedStorage.Packages.Vide)
local BurstArt = require(script.Parent.BurstArt)
local Style = require(script.Parent.Style)

local ItemArt = {}

-- The colours a rainbow glove runs through.
local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 70, 70)),
	ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 200, 50)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(80, 230, 100)),
	ColorSequenceKeypoint.new(0.75, Color3.fromRGB(70, 160, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 90, 255)),
})
local WHITE = Color3.new(1, 1, 1)
local EMPTY = Color3.fromRGB(205, 212, 235)

-- A shape in the picture. `middle` and `size` are shares of the picture's size; `round` rounds its corners by that
-- share of its size (0.5: a circle or an oval). Shapes with a higher `layer` lie on top.
local function shape(
	art: Frame,
	name: string,
	middle: Vector2,
	size: Vector2,
	color: Color3,
	round: number,
	layer: number
): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(middle.X, middle.Y)
	frame.Size = UDim2.fromScale(size.X, size.Y)
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.ZIndex = layer
	if round > 0 then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(round, 0)
		corner.Parent = frame
	end
	frame.Parent = art
	return frame
end

-- A line around a shape, `thickness` pixels thick: the dark cartoon edge, or the shape itself for a ring.
local function edge(frame: Frame, thickness: number, color: Color3?)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = color or Style.OUTLINE
	stroke.Thickness = thickness
	stroke.Parent = frame
end

-- A twinkle: a four-pointed sparkle.
local function twinkle(art: Frame, middle: Vector2, size: number, color: Color3)
	shape(art, "Twinkle", middle, Vector2.new(size, size * 0.26), color, 0.5, 9)
	shape(art, "Twinkle", middle, Vector2.new(size * 0.26, size), color, 0.5, 9)
end

local function sparkles(art: Frame, color: Color3)
	twinkle(art, Vector2.new(0.86, 0.15), 0.22, color)
	twinkle(art, Vector2.new(0.13, 0.2), 0.15, color)
	twinkle(art, Vector2.new(0.9, 0.68), 0.13, color)
end

local function rainbow(frame: Frame)
	frame.BackgroundColor3 = WHITE
	local gradient = Instance.new("UIGradient")
	gradient.Color = RAINBOW
	gradient.Rotation = 35
	gradient.Parent = frame
end

local function glove(art: Frame, look: Catalogue.GloveLook, line: number)
	if look.material == Enum.Material.Neon then
		local glow = shape(art, "Glow", Vector2.new(0.55, 0.47), Vector2.new(0.9, 0.86), look.glove, 0.5, 1)
		glow.BackgroundTransparency = 0.6
	end
	local cuff = shape(art, "Cuff", Vector2.new(0.58, 0.84), Vector2.new(0.46, 0.2), look.cuff, 0.3, 2)
	edge(cuff, line)
	local fist = shape(art, "Fist", Vector2.new(0.57, 0.45), Vector2.new(0.66, 0.62), look.glove, 0.5, 3)
	edge(fist, line)
	local thumb =
		shape(art, "Thumb", Vector2.new(0.26, 0.56), Vector2.new(0.26, 0.32), look.thumb or look.glove, 0.5, 4)
	edge(thumb, line)
	if look.rainbow then
		rainbow(fist)
		if look.thumb == nil then
			rainbow(thumb)
		end
	end
	-- A shine on the glove, brighter on a metal one.
	local shine = shape(art, "Shine", Vector2.new(0.46, 0.28), Vector2.new(0.2, 0.12), WHITE, 0.5, 5)
	shine.Rotation = -25
	shine.BackgroundTransparency = if look.material == Enum.Material.Metal then 0.05 else 0.45
	if look.sparkles ~= nil then
		sparkles(art, look.sparkles)
	end
end

local function spring(art: Frame, look: Catalogue.SpringLook, line: number)
	local colors = look.colors
	if look.shape == "Coil" then
		-- A coil seen from the side: rings in a row.
		for index = 0, 4 do
			local ring =
				shape(art, "Ring", Vector2.new(0.2 + index * 0.15, 0.5), Vector2.new(0.2, 0.6), WHITE, 0.5, index + 1)
			ring.BackgroundTransparency = 1
			edge(ring, math.max(2, line * 3), colors[index % #colors + 1])
		end
		return
	end
	-- A zigzag: straight pieces from bend to bend, taking the spring's colours in turn.
	local thickness = 0.1 * look.thickness / 0.28
	local bends: { Vector2 } = {}
	for index = 0, 6 do
		table.insert(bends, Vector2.new(0.1 + index * 0.8 / 6, if index % 2 == 0 then 0.34 else 0.66))
	end
	for index = 1, #bends - 1 do
		local from, to = bends[index], bends[index + 1]
		local along = to - from
		local piece = shape(
			art,
			"Piece",
			(from + to) / 2,
			Vector2.new(along.Magnitude + thickness * 0.6, thickness),
			colors[(index - 1) % #colors + 1],
			0.5,
			index
		)
		piece.Rotation = math.deg(math.atan2(along.Y, along.X))
		edge(piece, math.max(1, line * 0.75))
	end
end

local function splash(art: Frame, look: Catalogue.SplashLook, line: number)
	local foam = shape(art, "Foam", Vector2.new(0.5, 0.84), Vector2.new(0.86, 0.22), look.foam, 0.5, 1)
	edge(foam, line)
	local column = shape(art, "Column", Vector2.new(0.5, 0.6), Vector2.new(0.24, 0.44), WHITE, 0.5, 2)
	edge(column, line)
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Color = ColorSequence.new(look.drops, look.dropsFade)
	fade.Parent = column
	-- The crown of drops thrown up around it.
	local drops: { { number } } = {
		{ 0.18, 0.48, 0.14 },
		{ 0.82, 0.48, 0.14 },
		{ 0.28, 0.25, 0.12 },
		{ 0.72, 0.25, 0.12 },
		{ 0.5, 0.11, 0.13 },
	}
	for _, drop in drops do
		local blob =
			shape(art, "Drop", Vector2.new(drop[1], drop[2]), Vector2.new(drop[3], drop[3]), look.spray, 0.5, 3)
		edge(blob, line)
	end
	if look.sparkles ~= nil then
		sparkles(art, look.sparkles)
	end
end

local function comic(art: Frame, look: Catalogue.ComicLook, line: number)
	local word = BurstArt.word(look.light, look, math.max(1, line * 1.2))
	word.Size = UDim2.fromScale(1, 0.5)
	word.Rotation = -8
	word.Parent = art
end

local function title(art: Frame, item: Catalogue.Item, look: Catalogue.TitleLook, line: number)
	local tag = shape(art, "Tag", Vector2.new(0.5, 0.5), Vector2.new(1, 0.62), Style.OUTLINE, 0.25, 1)
	edge(tag, line, Catalogue.rarityColor(item.rarity))
	local words = Instance.new("TextLabel")
	words.Name = "Words"
	words.AnchorPoint = Vector2.new(0.5, 0.5)
	words.Position = UDim2.fromScale(0.5, 0.5)
	words.Size = UDim2.fromScale(0.88, 0.8)
	words.BackgroundTransparency = 1
	words.FontFace = Style.FONT
	words.Text = look.text
	words.TextColor3 = Catalogue.rarityColor(item.rarity)
	words.TextScaled = true
	words.TextWrapped = true
	words.ZIndex = 2
	words.Parent = tag
end

-- An empty slot: a circle with a line through it, in a pale colour that shows on the grey buttons too.
local function nothing(art: Frame, line: number)
	local ring = shape(art, "Empty", Vector2.new(0.5, 0.5), Vector2.new(0.62, 0.62), WHITE, 0.5, 1)
	ring.BackgroundTransparency = 1
	edge(ring, math.max(2, line * 2), EMPTY)
	local slash = shape(art, "Slash", Vector2.new(0.5, 0.5), Vector2.new(0.64, 0.08), EMPTY, 0.5, 2)
	slash.Rotation = -45
end

-- Draws an item, or an empty slot for nil, in a new frame that fills its parent. `pixels` is about how big it shows,
-- for the thickness of its lines.
function ItemArt.draw(item: Catalogue.Item?, pixels: number): Frame
	local art = Instance.new("Frame")
	art.Name = "Art"
	art.Size = UDim2.fromScale(1, 1)
	art.BackgroundTransparency = 1
	local line = math.max(1, pixels / 40)
	if item == nil then
		nothing(art, line)
	elseif item.glove ~= nil then
		glove(art, item.glove, line)
	elseif item.spring ~= nil then
		spring(art, item.spring, line)
	elseif item.hit ~= nil then
		BurstArt.star(item.hit).Parent = art
	elseif item.splash ~= nil then
		splash(art, item.splash, line)
	elseif item.comic ~= nil then
		comic(art, item.comic, line)
	elseif item.title ~= nil then
		title(art, item, item.title, line)
	end
	return art
end

-- A picture that follows an item id ("" for an empty slot), drawn again whenever the id changes. For use inside a Vide
-- component.
function ItemArt.live(id: () -> string, pixels: number): Frame
	local holder = Instance.new("Frame")
	holder.Name = "Picture"
	holder.Size = UDim2.fromScale(1, 1)
	holder.BackgroundTransparency = 1
	Vide.effect(function()
		local art = ItemArt.draw(Catalogue.item(id()), pixels)
		art.Parent = holder
		Vide.cleanup(function()
			art:Destroy()
		end)
	end)
	return holder
end

return ItemArt
