--!strict

-- A sign on two posts in the lobby: a title, a line under it, and a list of lines to fill in. The Punch Park board and
-- the weekly wins board are both one.
local Signboard = {}

export type Options = {
	name: string,
	-- Where the sign stands, on the floor, and the way its face looks (along the floor).
	floor: Vector3,
	facing: Vector3,
	-- The sign's width and height, in studs.
	size: Vector2,
	title: string,
	subtitle: string,
	-- How tall the title and the line under it are, in studs; the other lines share the rest of the sign.
	titleHeight: number,
	subtitleHeight: number,
	lineCount: number,
}

export type Signboard = {
	model: Model,
	subtitle: TextLabel,
	lines: { TextLabel },
}

local WHITE = Color3.fromRGB(255, 255, 255)
local GOLD = Color3.fromRGB(255, 196, 40)
local DARK = Color3.fromRGB(30, 36, 70)
local WOOD = Color3.fromRGB(150, 100, 60)
local FONT = Font.fromEnum(Enum.Font.FredokaOne)
local POST_HEIGHT = 2
local POST_WIDTH = 0.5
local THICKNESS = 0.4
local PIXELS_PER_STUD = 40
local TEXT_WIDTH = 0.9

local function piece(name: string, size: Vector3, cframe: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

function Signboard.build(options: Options): Signboard
	local model = Instance.new("Model")
	model.Name = options.name
	local flat = Vector3.new(options.facing.X, 0, options.facing.Z)
	local look = if flat.Magnitude > 0 then flat.Unit else Vector3.new(0, 0, -1)
	local base = CFrame.lookAt(options.floor, options.floor + look)
	local width, height = options.size.X, options.size.Y

	local sign =
		piece("Sign", Vector3.new(width, height, THICKNESS), base * CFrame.new(0, POST_HEIGHT + height / 2, 0), DARK)
	sign.Parent = model
	model.PrimaryPart = sign
	local postSide = width / 2 - 1
	for _, side in { -1, 1 } do
		local name = if side < 0 then "LeftPost" else "RightPost"
		local spot = base * CFrame.new(side * postSide, POST_HEIGHT / 2, 0)
		local post = piece(name, Vector3.new(POST_WIDTH, POST_HEIGHT, POST_WIDTH), spot, WOOD)
		post.Parent = model
	end

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PIXELS_PER_STUD
	gui.LightInfluence = 0
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Parent = gui
	local function line(order: number, text: string, share: number, color: Color3): TextLabel
		local label = Instance.new("TextLabel")
		label.LayoutOrder = order
		label.Size = UDim2.fromScale(TEXT_WIDTH, share)
		label.BackgroundTransparency = 1
		label.Text = text
		label.TextScaled = true
		label.TextColor3 = color
		label.FontFace = FONT
		label.Parent = gui
		return label
	end
	line(1, options.title, options.titleHeight / height, GOLD)
	local subtitle = line(2, options.subtitle, options.subtitleHeight / height, WHITE)
	local rest = math.max(0, height - options.titleHeight - options.subtitleHeight)
	local lineShare = rest / height / math.max(1, options.lineCount)
	local lines: { TextLabel } = {}
	for index = 1, options.lineCount do
		table.insert(lines, line(2 + index, "", lineShare, WHITE))
	end
	gui.Parent = sign

	return { model = model, subtitle = subtitle, lines = lines }
end

return Signboard
