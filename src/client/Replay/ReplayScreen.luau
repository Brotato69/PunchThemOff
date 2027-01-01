--!strict

-- The screen of the knockout replay: the picture between two bars, as in a film, with who did it at the top and the two
-- buttons at the bottom; the comic lines and the word of the hit; the stripes that sweep the film on and off; and the
-- wave that takes the player back to the lobby. It draws what it is told, and nothing moves by itself: ReplayView
-- decides what happens when.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local UiScale = require(ReplicatedStorage.Shared.Game.UiScale)
local Vide = require(ReplicatedStorage.Packages.Vide)
local BurstArt = require(script.Parent.Parent.UI.BurstArt)
local Focus = require(script.Parent.Parent.UI.Focus)
local Style = require(script.Parent.Parent.UI.Style)
local ReplayScene = require(script.Parent.ReplayScene)

local create = Vide.create

local ReplayScreen = {}

export type Options = {
	-- The comic word of the hit, in this look. Nil: the puncher wears none.
	word: string?,
	comic: Catalogue.ComicLook?,
	onSkip: () -> (),
	onWatch: () -> (),
}

export type ReplayScreen = {
	-- The picture, and what is in it.
	viewport: ViewportFrame,
	world: WorldModel,
	camera: Camera,
	-- The size of the picture in pixels, and which share of its height is not behind a bar.
	size: () -> Vector2,
	share: () -> number,
	-- Shows or hides the film (the stripes and the wave are apart from it).
	show: (film: boolean) -> (),
	-- The line at the top ("Anna knocked you off!").
	say: (message: string) -> (),
	-- Whether there is still a match to watch: if not, that button goes.
	canWatch: (can: boolean) -> (),
	-- How much of the film is over, from 0 to 1.
	progress: (share: number) -> (),
	-- Where the edge of the sea is in the picture (as shares of its width and height), and how many degrees it is turned.
	horizon: (at: Vector2, turned: number) -> (),
	-- The hit was `since` seconds ago, at this place in the picture, where one stud is `stud` pixels. `scale` is how big it
	-- is drawn. `calm`: only the word.
	impact: (since: number, at: Vector2, stud: number, scale: number, calm: boolean) -> (),
	-- The stripes: they cover everything at 0.5, and are gone at 0 and at 1.
	stripes: (share: number) -> (),
	-- The wave: 0 is none of it, 1 covers everything.
	wave: (level: number) -> (),
}

-- Over everything else on the screen, except Roblox's own buttons.
local DISPLAY_ORDER = 100
-- The sky from high up to the horizon, and the sea below it, as far away as it goes.
local SKY = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(70, 160, 232)),
	ColorSequenceKeypoint.new(0.3, Color3.fromRGB(116, 196, 244)),
	ColorSequenceKeypoint.new(0.497, Color3.fromRGB(208, 240, 252)),
	ColorSequenceKeypoint.new(0.5, ReplayScene.SEA:Lerp(Color3.new(1, 1, 1), 0.25)),
	ColorSequenceKeypoint.new(1, ReplayScene.SEA),
})
-- The bars, in the HUD's units: the title and the message are in the top one, the buttons in the bottom one.
local TOP_BAR = 74
local BUTTON = Vector2.new(206, 50)
local BUTTON_GAP = 14
local BAR_ROOM = 10
-- A button is never lower than this, in pixels, so a thumb can hit it. (Then it is wider too.)
local THUMB = 44
-- The lines that fly out from the hit: how many, and for how long.
local LINES = 22
local LINE_SECONDS = 0.34
-- The word of the hit: how many studs wide its place is, and how long it pops in, stays and goes.
local WORD_STUDS = 5.2
local WORD_IN, WORD_HOLD, WORD_OUT = 0.1, 0.45, 0.15
-- The white flash of the hit: how long it lasts, and how white it is.
local FLASH_SECONDS = 0.13
local FLASH = 0.45
-- The stripes, from the first to the last one, and how many degrees they lean over.
local STRIPES = { Style.BLUE, Style.YELLOW, Style.RED, Style.OUTLINE }
local LEAN = 18
-- The wave: its colours, from the back to the front, and how wide a bump on top of it is, as a share of the screen's
-- height.
local WATERS = { Color3.fromRGB(240, 251, 255), Color3.fromRGB(120, 218, 240), Color3.fromRGB(38, 172, 216) }
local BUMP = 0.17

local function screenSize(): Vector2
	local camera = Workspace.CurrentCamera
	return if camera ~= nil then camera.ViewportSize else Vector2.new(1280, 720)
end

-- A part of the screen that is as big as all of it.
local function layer(name: string, zIndex: number, props: { [any]: any }): Frame
	props.Name = name
	props.Size = UDim2.fromScale(1, 1)
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.BorderSizePixel = 0
	props.ZIndex = zIndex
	return create("Frame")(props) :: Frame
end

local function plain(name: string, props: { [any]: any }): Frame
	props.Name = name
	props.BorderSizePixel = 0
	return create("Frame")(props) :: Frame
end

-- One row of the wave: water with bumps on top.
local function waveRow(color: Color3, zIndex: number, across: number, count: number): Frame
	local bumps: { Instance } = {}
	for index = 1, count do
		table.insert(
			bumps,
			plain("Bump", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset((index - 2) * across * 0.78, across * 0.42),
				Size = UDim2.fromOffset(across, across),
				BackgroundColor3 = color,
				create("UICorner")({ CornerRadius = UDim.new(1, 0) }),
			})
		)
	end
	return layer("Row", zIndex, {
		plain("Water", {
			Position = UDim2.fromOffset(0, across * 0.42),
			Size = UDim2.fromScale(1.2, 1.4),
			BackgroundColor3 = color,
		}),
		bumps,
	})
end

local function build(playerGui: Instance, options: Options): ReplayScreen
	local shown = Vide.source(false)
	local mayWatch = Vide.source(true)
	local message = Vide.source("")
	-- The sizes for this screen, with the room that the edges of the device take at the bottom.
	local full = screenSize()
	local unit = UiScale.forHeight(full.Y)
	local under = GuiService:GetInsetArea(Enum.ScreenInsets.None).Max.Y
		- GuiService:GetInsetArea(Enum.ScreenInsets.CoreUISafeInsets).Max.Y
	local button = BUTTON * math.max(unit, THUMB / BUTTON.Y)
	local topBar = TOP_BAR * unit
	local bottomBar = button.Y + 2 * BAR_ROOM * unit + math.max(under, 0)

	local camera = create("Camera")({}) :: Camera
	local world = create("WorldModel")({}) :: WorldModel
	local viewport = create("ViewportFrame")({
		Name = "Picture",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 2,
		CurrentCamera = camera,
		Ambient = Color3.fromRGB(178, 184, 196),
		LightColor = Color3.fromRGB(255, 246, 228),
		camera :: Instance,
		world :: Instance,
	}) :: ViewportFrame

	-- The sky and the sea at the horizon: a square that moves and turns with it, big enough to always cover the picture.
	local sky = plain("Sky", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.new(1, 1, 1),
		create("UIGradient")({ Rotation = 90, Color = SKY }),
	})

	local lines: { { frame: Frame, angle: number, from: number, thick: number } } = {}
	local lineFrames: { Frame } = {}
	local random = Random.new(7)
	for index = 1, LINES do
		local line = plain("Line", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.new(1, 1, 1),
			Visible = false,
			create("UIGradient")({
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.35, 0.25),
					NumberSequenceKeypoint.new(1, 0),
				}),
			}),
		})
		table.insert(lineFrames, line)
		table.insert(lines, {
			frame = line,
			angle = (index + random:NextNumber(-0.35, 0.35)) * 2 * math.pi / LINES,
			from = random:NextNumber(0.3, 0.42),
			thick = random:NextNumber(0.006, 0.02),
		})
	end
	local word, comic = options.word, options.comic
	local pop = create("UIScale")({ Scale = 0 }) :: UIScale
	local wordPlace = plain("WordPlace", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Rotation = -7,
		pop,
		if word ~= nil and comic ~= nil then BurstArt.word(word, comic, 4 * unit) else nil,
	})
	local flash = layer("Flash", 4, { BackgroundColor3 = Color3.new(1, 1, 1) })

	-- The bars, with what is on them.
	local top = plain("Top", {
		Size = UDim2.new(1, 0, 0, topBar),
		BackgroundColor3 = Style.OUTLINE,
		ZIndex = 5,
		Style.text({
			Name = "Title",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 9 * unit),
			Size = UDim2.new(0.56, 0, 0, 34 * unit),
			TextColor3 = Style.YELLOW,
			Comic = true,
			StrokeThickness = 2.5,
			Text = "Knockout replay",
		}),
		Style.text({
			Name = "Message",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 45 * unit),
			Size = UDim2.new(0.56, 0, 0, 22 * unit),
			StrokeThickness = 1.5,
			Text = message,
		}),
	})
	local progress = plain("Progress", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Style.YELLOW })
	local skip = Style.button({
		Name = "Skip",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(button.X, button.Y),
		BackgroundColor3 = Style.BLUE,
		Text = "Skip",
		Activated = options.onSkip,
	}) :: TextButton
	local buttons = plain("Buttons", {
		Position = UDim2.fromOffset(0, BAR_ROOM * unit),
		Size = UDim2.new(1, 0, 0, button.Y),
		BackgroundTransparency = 1,
		Focus.INSIDE,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, BUTTON_GAP * unit),
		}),
		skip,
		Style.button({
			Name = "Watch",
			LayoutOrder = 2,
			Size = UDim2.fromOffset(button.X, button.Y),
			BackgroundColor3 = Style.GREEN,
			Text = "Watch match",
			Visible = mayWatch,
			Activated = options.onWatch,
		}),
	})
	local bottom = plain("Bottom", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, bottomBar),
		BackgroundColor3 = Style.OUTLINE,
		ZIndex = 5,
		plain("Line", {
			AnchorPoint = Vector2.new(0, 1),
			Size = UDim2.new(1, 0, 0, math.max(4 * unit, 3)),
			BackgroundColor3 = Style.OUTLINE:Lerp(Style.WHITE, 0.25),
			progress,
		}),
		buttons,
	})

	local stripes: { Frame } = {}
	for _, color in STRIPES do
		table.insert(
			stripes,
			plain("Stripe", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Rotation = LEAN,
				BackgroundColor3 = color,
				Visible = false,
			})
		)
	end
	local across = BUMP * full.Y
	local rows: { Frame } = {}
	for index, color in WATERS do
		table.insert(rows, waveRow(color, index, across, math.ceil(full.X * 1.2 / (across * 0.78)) + 3))
	end
	local wave = layer("Wave", 3, { ClipsDescendants = true, Visible = false, rows })

	local gui = create("ScreenGui")({
		Name = "KnockoutReplay",
		DisplayOrder = DISPLAY_ORDER,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.None,
		ClipToDeviceSafeArea = false,
		SafeAreaCompatibility = Enum.SafeAreaCompatibility.None,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,

		-- (It takes every click and tap, so nothing under it is pressed.)
		layer("Film", 1, {
			Active = true,
			ClipsDescendants = true,
			Visible = shown,
			layer("Behind", 1, { sky }),
			viewport,
			layer("Ink", 3, { lineFrames, wordPlace }),
			flash,
			top,
			bottom,
		}),
		layer("Stripes", 2, { ClipsDescendants = true, stripes }),
		wave,
	}) :: ScreenGui
	gui.Parent = playerGui

	-- A controller's selection does not stay behind on a button that is gone.
	local function letGo()
		local selected = GuiService.SelectedObject
		if selected ~= nil and selected:IsDescendantOf(gui) then
			GuiService.SelectedObject = nil
		end
	end
	Vide.cleanup(function()
		letGo()
		gui:Destroy()
	end)

	return {
		viewport = viewport,
		world = world,
		camera = camera,
		size = screenSize,
		share = function(): number
			return 1 - (topBar + bottomBar) / math.max(screenSize().Y, 1)
		end,
		show = function(film: boolean)
			if film == shown() then
				return
			end
			shown(film)
			if not film then
				letGo()
			elseif UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
				GuiService.SelectedObject = skip
			end
		end,
		say = function(line: string)
			message(line)
		end,
		canWatch = function(can: boolean)
			mayWatch(can)
		end,
		progress = function(share: number)
			progress.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
		end,
		horizon = function(at: Vector2, turned: number)
			local size = screenSize()
			local side = 4 * math.max(size.X, size.Y)
			-- (Further out of the picture than this, all of it is sea or sky anyway.)
			sky.Position = UDim2.fromScale(math.clamp(at.X, 0, 1), math.clamp(at.Y, -1.4, 2.4))
			sky.Size = UDim2.fromOffset(side, side)
			sky.Rotation = turned
		end,
		impact = function(since: number, at: Vector2, stud: number, scale: number, calm: boolean)
			local size = screenSize()
			local place = UDim2.fromScale(at.X, at.Y)
			local white = if since >= 0 and not calm then FLASH * (1 - since / FLASH_SECONDS) else 0
			flash.BackgroundTransparency = 1 - math.max(white, 0)

			local out = since / LINE_SECONDS
			for _, line in lines do
				local visible = out >= 0 and out < 1 and not calm
				line.frame.Visible = visible
				if visible then
					local length = 0.75 * size.Y
					local middle = Vector2.new(math.cos(line.angle), math.sin(line.angle))
						* ((line.from + 0.35 * out) * size.Y + length / 2)
					line.frame.Position = place + UDim2.fromOffset(middle.X, middle.Y)
					line.frame.Size = UDim2.fromOffset(length, math.max(line.thick * size.Y * (1 - out), 1))
					line.frame.Rotation = math.deg(line.angle)
				end
			end

			-- The word pops in, a little too big for a moment, grows slowly while it stays, and shrinks away.
			local popped = since / WORD_IN
			local going = (since - WORD_IN - WORD_HOLD) / WORD_OUT
			pop.Scale = if since < 0
				then 0
				elseif popped < 1 then popped * (1 + 0.6 * math.sin(math.pi * popped) * popped)
				elseif going < 0 then 1.06 + 0.06 * going * WORD_OUT / WORD_HOLD
				else math.max(1.06 * (1 - going), 0)
			local side = WORD_STUDS * scale * stud
			wordPlace.Size = UDim2.fromOffset(side, side)
			wordPlace.Position = place - UDim2.fromOffset(0, side * 0.62)
		end,
		stripes = function(share: number)
			local size = screenSize()
			-- All of them together are wider than the screen, so for a moment nothing shows between them.
			local room = size.X + 2 * math.tan(math.rad(LEAN)) * size.Y
			local wide = room * 1.45 / #stripes
			local band = wide * #stripes
			local middle = size.X / 2 + (share * 2 - 1) * (band + room) / 2
			for index, stripe in stripes do
				stripe.Visible = share > 0 and share < 1
				stripe.Position = UDim2.fromOffset(middle + band / 2 - (index - 0.5) * wide, size.Y / 2)
				stripe.Size = UDim2.fromOffset(wide + 3, size.Y * 1.7)
			end
		end,
		wave = function(level: number)
			wave.Visible = level > 0
			for index, row in rows do
				-- (The rows at the back come up a little before the one in front, and they slide along each other.)
				local up = math.min(level * (1 + 0.08 * (#rows - index)), 1)
				local slide = across * (if index % 2 == 1 then 0.5 * (1 - up) - 0.9 else -0.6 * (1 - up))
				row.Position = UDim2.new(0, slide, 1.02 - 1.25 * up, 0)
			end
		end,
	}
end

-- Puts the screen into `playerGui`, with the film still hidden. Also gives what takes it all away again.
function ReplayScreen.mount(playerGui: Instance, options: Options): (ReplayScreen, () -> ())
	local destroy, screen = Vide.root(function(): ReplayScreen
		return build(playerGui, options)
	end)
	return screen, destroy
end

return ReplayScreen
