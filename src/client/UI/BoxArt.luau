--!strict

-- The picture of a weekly box: a purple box with a gold ribbon and bow, drawn with plain shapes like the item pictures
-- (see ItemArt). It fills its parent, which should be square.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Vide = require(ReplicatedStorage.Packages.Vide)
local Style = require(script.Parent.Style)

local create = Vide.create

local BoxArt = {}

local LID = Color3.fromRGB(176, 110, 245)

-- A shape of the box. `middle` and `size` are shares of the picture's size.
local function part(name: string, middle: Vector2, size: Vector2, color: Color3, line: number, layer: number): Frame
	return create("Frame")({
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(middle.X, middle.Y),
		Size = UDim2.fromScale(size.X, size.Y),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		ZIndex = layer,
		create("UICorner")({ CornerRadius = UDim.new(0.18, 0) }),
		create("UIStroke")({ Color = Style.OUTLINE, Thickness = line }),
	}) :: Frame
end

-- Draws the box in a new frame that fills its parent. `pixels` is about how big it shows, for the thickness of its
-- lines.
function BoxArt.draw(pixels: number): Frame
	local line = math.max(1.5, pixels / 36)
	local art = create("Frame")({
		Name = "Box",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}) :: Frame
	part("Body", Vector2.new(0.5, 0.66), Vector2.new(0.7, 0.52), Style.PURPLE, line, 1).Parent = art
	part("Lid", Vector2.new(0.5, 0.39), Vector2.new(0.84, 0.18), LID, line, 2).Parent = art
	part("RibbonDown", Vector2.new(0.5, 0.66), Vector2.new(0.15, 0.52), Style.GOLD, line, 3).Parent = art
	part("RibbonLid", Vector2.new(0.5, 0.39), Vector2.new(0.17, 0.18), Style.GOLD, line, 4).Parent = art
	local left = part("BowLeft", Vector2.new(0.39, 0.23), Vector2.new(0.22, 0.15), Style.GOLD, line, 3)
	left.Rotation = 22
	left.Parent = art
	local right = part("BowRight", Vector2.new(0.61, 0.23), Vector2.new(0.22, 0.15), Style.GOLD, line, 3)
	right.Rotation = -22
	right.Parent = art
	part("Knot", Vector2.new(0.5, 0.27), Vector2.new(0.12, 0.12), Style.YELLOW, line, 5).Parent = art
	return art
end

return BoxArt
