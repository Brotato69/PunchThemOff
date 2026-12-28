--!strict

-- A big wooden sign in the lobby with a list of the best players on it: a carved title, three rows with a place, a face,
-- a name and a number, and a line of small print. A longer list turns its pages by itself. The Punch-a-Pop scores and
-- the weekly wins each have one. It is only there to look at: nothing bumps into it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local ParkRules = require(ReplicatedStorage.Shared.Game.ParkRules)
local Safely = require(ReplicatedStorage.Shared.Safely)
local Props = require(script.Parent.Art.Props)
local Shapes = require(script.Parent.Art.Shapes)

local Signboard = {}

export type Options = {
	name: string,
	-- Where the sign stands, on the floor, and the way its face looks (along the floor).
	floor: Vector3,
	facing: Vector3,
	-- The sign's width and height, in studs.
	size: Vector2,
	title: string,
	-- The small print under the list.
	note: string,
	-- A red boxing glove on either side of the title.
	gloves: boolean?,
}

-- One player on the list.
export type Entry = {
	userId: number,
	name: string,
	value: number,
}

export type Signboard = {
	model: Model,
	-- Shows this list, best first, or `emptyText` when nobody is on it.
	show: (entries: { Entry }, emptyText: string) -> (),
	setNote: (note: string) -> (),
	stop: () -> (),
}

local WOOD = Enum.Material.Wood
-- The two posts: how wide they are, and how far they stick out above and below the board between them, in studs.
local POST = 1.15
local POST_TOP = 0.9
-- The plank with the title, and the planks around the list.
local HEADER = 2.5
local FOOT = 0.85
local BOARD_BOTTOM = 1.5
local FRAME = 0.5
-- The board between the posts.
local THICKNESS = 0.6
local PIXELS = 48

local ROWS = 3
local PAGE_SECONDS = 5

-- How big the lobby's two signs are (across, up), in studs.
local POP_SIGN = Vector2.new(17, 10.4)
local WINS_SIGN = Vector2.new(11.6, 8.8)

local TITLE_FONT = Font.fromEnum(Enum.Font.LuckiestGuy)
local TEXT_FONT = Font.fromEnum(Enum.Font.FredokaOne)

local function surface(part: BasePart, name: string): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = name
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PIXELS
	gui.LightInfluence = 0.25
	gui.Parent = part
	return gui
end

local function text(parent: Instance, name: string, frame: { x: number, y: number, w: number, h: number }): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Position = UDim2.fromScale(frame.x, frame.y)
	label.Size = UDim2.fromScale(frame.w, frame.h)
	label.BackgroundTransparency = 1
	label.FontFace = TEXT_FONT
	label.TextColor3 = Shapes.WHITE
	label.TextScaled = true
	label.Text = ""
	label.Parent = parent
	return label
end

-- The wooden sign itself. Returns the plank for the title, the dark board for the list and the plank for the small print.
local function build(model: Model, base: CFrame, size: Vector2): (Part, Part, Part)
	local width, height = size.X, size.Y
	local inner = width - POST * 2 + 0.5
	local headerY = height - HEADER / 2
	local listTop = height - HEADER
	local listBottom = BOARD_BOTTOM + FOOT
	local warm = Shapes.WOOD:Lerp(Shapes.WOOD_LIGHT, 0.35)

	for _, side in { -1, 1 } do
		local post = base * CFrame.new(side * (width / 2 - POST / 2), 0, 0)
		local tall = height - POST_TOP
		Shapes.place(
			model,
			"Post",
			Shapes.block(Vector3.new(POST, tall, POST), post * CFrame.new(0, tall / 2, 0), Shapes.WOOD, WOOD),
			-- A collar around its top, and a foot tied with rope.
			Shapes.block(Vector3.new(POST + 0.5, 0.95, POST + 0.5), post * CFrame.new(0, tall - 0.75, 0), warm, WOOD),
			Shapes.block(Vector3.new(POST - 0.1, 0.5, POST - 0.1), post * CFrame.new(0, tall + 0.2, 0), warm, WOOD),
			Shapes.block(Vector3.new(POST + 0.3, 0.8, POST + 0.3), post * CFrame.new(0, 0.4, 0), warm, WOOD),
			Shapes.block(Vector3.new(POST + 0.4, 0.2, POST + 0.4), post * CFrame.new(0, 0.95, 0), Shapes.ROPE),
			Shapes.block(Vector3.new(POST + 0.34, 0.18, POST + 0.34), post * CFrame.new(0, 1.2, 0), Shapes.ROPE)
		)
		Shapes.place(
			model,
			"Frame",
			Shapes.block(
				Vector3.new(FRAME, listTop - listBottom, THICKNESS + 0.1),
				base * CFrame.new(side * (inner / 2 - FRAME / 2), (listTop + listBottom) / 2, 0),
				warm,
				WOOD
			)
		)
	end

	local header = Shapes.block(
		Vector3.new(inner + 0.5, HEADER, THICKNESS + 0.3),
		base * CFrame.new(0, headerY, -0.05),
		Shapes.WOOD:Lerp(Shapes.WOOD_LIGHT, 0.15),
		WOOD
	)
	local foot = Shapes.block(
		Vector3.new(inner, FOOT, THICKNESS + 0.2),
		base * CFrame.new(0, BOARD_BOTTOM + FOOT / 2, 0),
		Shapes.WOOD:Lerp(Shapes.WOOD_LIGHT, 0.15),
		WOOD
	)
	local list = Shapes.block(
		Vector3.new(inner - FRAME * 2, listTop - listBottom, THICKNESS - 0.2),
		base * CFrame.new(0, (listTop + listBottom) / 2, 0),
		Shapes.SLATE
	)
	Shapes.place(model, "Header", header)
	Shapes.place(model, "Foot", foot)
	Shapes.place(model, "List", list)
	-- (Players on the arena see the back of it.)
	Shapes.place(
		model,
		"Back",
		Shapes.block(
			Vector3.new(inner - FRAME * 2, listTop - listBottom, 0.1),
			base * CFrame.new(0, (listTop + listBottom) / 2, THICKNESS / 2 - 0.05),
			Shapes.WOOD,
			WOOD
		)
	)
	Shapes.place(
		model,
		"Cap",
		Shapes.block(
			Vector3.new(inner + 0.9, 0.3, THICKNESS + 0.6),
			base * CFrame.new(0, height + 0.05, -0.05),
			Shapes.WOOD_LIGHT,
			WOOD
		)
	)
	-- The slate is made of three boards, with a dark line between them.
	for row = 1, ROWS - 1 do
		local y = listBottom + (listTop - listBottom) * row / ROWS
		Shapes.place(
			model,
			"Seam",
			Shapes.block(Vector3.new(inner - FRAME * 2, 0.06, THICKNESS - 0.17), base * CFrame.new(0, y, 0), Shapes.INK)
		)
	end
	return header, list, foot
end

function Signboard.build(options: Options): Signboard
	local model = Instance.new("Model")
	model.Name = options.name
	local flat = Vector3.new(options.facing.X, 0, options.facing.Z)
	local look = if flat.Magnitude > 0 then flat.Unit else -Vector3.zAxis
	local base = CFrame.lookAt(options.floor, options.floor + look)
	local header, list, foot = build(model, base, options.size)
	model.PrimaryPart = header

	local title = text(surface(header, "Title"), "Title", {
		x = if options.gloves then 0.18 else 0.05,
		y = 0.14,
		w = if options.gloves then 0.64 else 0.9,
		h = 0.8,
	})
	title.Text = options.title
	title.FontFace = TITLE_FONT
	title.TextColor3 = Shapes.CREAM
	local edge = Instance.new("UIStroke")
	edge.Color = Shapes.WOOD_DARK:Lerp(Shapes.INK, 0.5)
	edge.Thickness = 4
	edge.Parent = title
	if options.gloves then
		for _, side in { -1, 1 } do
			local spot = base * CFrame.new(side * (options.size.X / 2 - 1.35), options.size.Y - HEADER / 2, -0.5)
			Props.boxingGlove(model, spot * CFrame.Angles(0, 0, math.rad(side * -16)), 2.5, -side)
		end
	end
	local note = text(surface(foot, "Note"), "Note", { x = 0.04, y = 0.16, w = 0.92, h = 0.7 })
	note.Text = options.note
	note.TextColor3 = Shapes.CREAM

	local gui = surface(list, "Rows")
	local empty = text(gui, "Empty", { x = 0.06, y = 0.3, w = 0.88, h = 0.4 })
	empty.TextWrapped = true
	local rows: { { place: TextLabel, face: ImageLabel, name: TextLabel, value: TextLabel } } = {}
	for index = 1, ROWS do
		local top = (index - 1) / ROWS
		local tall = 1 / ROWS
		local place = text(gui, "Place", { x = 0.03, y = top + tall * 0.18, w = 0.13, h = tall * 0.64 })
		place.TextColor3 = Shapes.CREAM
		local face = Instance.new("ImageLabel")
		face.Name = "Face"
		face.AnchorPoint = Vector2.new(0.5, 0.5)
		face.Position = UDim2.fromScale(0.235, top + tall / 2)
		face.Size = UDim2.fromScale(1, tall * 0.88)
		face.BackgroundTransparency = 1
		face.ScaleType = Enum.ScaleType.Fit
		face.Parent = gui
		local name = text(gui, "Name", { x = 0.32, y = top + tall * 0.18, w = 0.44, h = tall * 0.64 })
		name.TextXAlignment = Enum.TextXAlignment.Left
		local value = text(gui, "Value", { x = 0.77, y = top + tall * 0.14, w = 0.19, h = tall * 0.72 })
		value.TextXAlignment = Enum.TextXAlignment.Right
		rows[index] = { place = place, face = face, name = name, value = value }
	end

	Shapes.fadesInTheWay(model)

	local shown: { Entry } = {}
	local emptyText = ""
	local page = 1

	local function draw()
		local pages = math.max(1, math.ceil(#shown / ROWS))
		if page > pages then
			page = 1
		end
		empty.Text = if #shown == 0 then emptyText else ""
		for index, row in rows do
			local rank = (page - 1) * ROWS + index
			local entry = shown[rank]
			row.place.Text = if entry ~= nil then `#{rank}` else ""
			row.name.Text = if entry ~= nil then entry.name else ""
			row.value.Text = if entry ~= nil then tostring(entry.value) else ""
			row.face.Image = if entry ~= nil and entry.userId > 0
				then `rbxthumb://type=AvatarHeadShot&id={entry.userId}&w=60&h=60`
				else ""
		end
	end

	local turning = Safely.loop("Signboard", PAGE_SECONDS, function()
		if #shown > ROWS then
			page += 1
			draw()
		end
	end)

	return {
		model = model,
		show = function(entries: { Entry }, whenEmpty: string)
			shown = entries
			emptyText = whenEmpty
			draw()
		end,
		setNote = function(newNote: string)
			note.Text = newNote
		end,
		stop = function()
			task.cancel(turning)
			model:Destroy()
		end,
	}
end

-- The lobby's two signs, each at its place: the best scores behind the field of Punch-a-Pop, and the weekly wins in the
-- corner. (They are here, and not with the parts of the game that fill them, because the copy of the lobby for editing
-- in Studio has them too: see scripts/preview/lobby.luau.)
function Signboard.punchAPop(): Signboard
	return Signboard.build({
		name = "Board",
		floor = ParkRules.spot(Config.lobby, Config.park.board),
		facing = Vector3.zAxis,
		size = POP_SIGN,
		title = "PUNCH-A-POP",
		note = "Walk in to play! First punch wins the pop.",
		gloves = true,
	})
end

function Signboard.weeklyWins(): Signboard
	local lobby = Config.lobby
	local floor = lobby.center + lobby.leaderboardOffset
	return Signboard.build({
		name = "WeeklyWinsBoard",
		floor = floor,
		facing = lobby.center + lobby.spawnOffset - floor,
		size = WINS_SIGN,
		title = "WEEKLY WINS",
		note = "",
	})
end

return Signboard
