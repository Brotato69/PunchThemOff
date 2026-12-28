--!strict

-- The look of the shop (the owner's Glove Bay design of 24 Dec 2026): a tropical surf shop in navy, turquoise, coral,
-- gold and cream, with dark letters on light cards and white ones on navy, few outlines, round corners and soft
-- shadows. Only the shop uses it: the other windows keep the look of Style.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local HudText = require(ReplicatedStorage.Shared.Game.HudText)
local Vide = require(ReplicatedStorage.Packages.Vide)
local Style = require(script.Parent.Parent.Style)

local create = Vide.create
local source = Vide.source

local function rgb(red: number, green: number, blue: number): Color3
	return Color3.fromRGB(red, green, blue)
end

local ShopStyle = {
	WHITE = Color3.new(1, 1, 1),
	NAVY = rgb(20, 44, 73),
	-- Darker navy, for the coin counter's well.
	INK = rgb(11, 27, 48),
	-- The turquoise column behind the tabs, the darker turquoise in it, and the tabs themselves.
	TURQUOISE = rgb(22, 184, 170),
	LAGOON = rgb(12, 150, 146),
	MINT = rgb(178, 238, 227),
	-- The open tab, and its cream edge.
	CORAL = rgb(250, 100, 58),
	LEAF = rgb(64, 160, 72),
	GOLD = rgb(255, 196, 61),
	BRASS = rgb(196, 124, 14),
	-- The page, the cards on it, their edge, and the backdrop of a product's picture.
	CREAM = rgb(255, 241, 214),
	CARD = rgb(255, 250, 240),
	EDGE = rgb(232, 210, 170),
	STUDIO = rgb(246, 230, 202),
	-- Words that matter less.
	SOFT = rgb(92, 104, 122),
	-- What a button says with its colour: it can be bought, it can be put on, it cannot be used now, close or cancel.
	GREEN = rgb(30, 154, 60),
	BLUE = rgb(28, 112, 204),
	GREY = rgb(128, 136, 148),
	RED = rgb(226, 62, 56),
	-- Words that say why something cannot be done yet.
	WARNING = rgb(188, 62, 28),
	-- What the player is wearing.
	WORN = rgb(178, 232, 170),
	WORN_INK = rgb(18, 84, 40),
}

-- The round corner every card, button and picture has, and the window's own, in pixels.
ShopStyle.ROUND = 14
ShopStyle.WINDOW_ROUND = 24
-- How much of a button's height is the darker lip along its bottom, in pixels.
local LIP = 4
-- A part of a page that scrolls: the room kept around its cards, for their edges and shadows, and the room its scroll
-- bar has to itself at the right.
ShopStyle.SCROLL_MARGIN = 6
ShopStyle.SCROLL_BAR = 9

ShopStyle.corner = Style.corner

-- A line around something.
function ShopStyle.edge(color: any, thickness: any): Instance
	return create("UIStroke")({
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = color,
		Thickness = thickness,
	})
end

-- A soft shadow under a window or a card, `size` pixels wide.
function ShopStyle.shadow(size: number): Instance
	return create("UIShadow")({
		BlurRadius = UDim.new(0, size),
		Color = ShopStyle.NAVY,
		Offset = UDim2.fromOffset(0, math.ceil(size / 3)),
		Transparency = 0.72,
	})
end

-- Words, navy and without an outline unless the props say otherwise. `Headline = true` uses the headline letters, always
-- in capitals. With a `TextSize` the words keep that size and the label is as wide as they are; without one they shrink
-- to fit the label's box.
function ShopStyle.text(props: { [any]: any }): Instance
	props.BackgroundTransparency = 1
	props.FontFace = if props.Headline == true then Style.COMIC else Style.FONT
	if props.Headline == true then
		local words = props.Text
		if type(words) == "string" then
			props.Text = string.upper(words)
		elseif type(words) == "function" then
			props.Text = function(): string
				return string.upper(words())
			end
		end
	end
	props.Headline = nil
	props.TextColor3 = props.TextColor3 or ShopStyle.NAVY
	if props.TextSize == nil then
		props.TextScaled = true
	else
		props.AutomaticSize = Enum.AutomaticSize.X
	end
	return create("TextLabel")(props)
end

-- Things side by side, in the middle of their parent, `gap` pixels apart.
function ShopStyle.row(gap: number): Instance
	return create("UIListLayout")({
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, gap),
	})
end

-- A button with a darker lip along its bottom, into which it sinks while it is pressed. `Color` is its colour (or a
-- function that gives it), `Radius` its round corners; everything in the list part of the props goes on its face.
function ShopStyle.button(props: { [any]: any }): Instance
	local color: any = props.Color
	local radius: number = props.Radius or ShopStyle.ROUND
	local content: { Instance } = {}
	while props[1] ~= nil do
		table.insert(content, table.remove(props, 1) :: any)
	end
	props.Color = nil
	props.Radius = nil
	local function read(): Color3
		return if type(color) == "function" then color() else color
	end
	local state = source(Enum.GuiState.Idle :: Enum.GuiState)

	props.AutoButtonColor = false
	props.BackgroundColor3 = function(): Color3
		return read():Lerp(ShopStyle.INK, 0.34)
	end
	props.BorderSizePixel = 0
	props.Text = ""
	table.insert(props, ShopStyle.corner(radius))
	table.insert(props, Vide.changed("GuiState", state) :: any)
	table.insert(
		props,
		create("Frame")({
			Name = "Face",
			Position = function(): UDim2
				return UDim2.fromOffset(0, if state() == Enum.GuiState.Press then LIP - 1 else 0)
			end,
			Size = UDim2.new(1, 0, 1, -LIP),
			BackgroundColor3 = function(): Color3
				local now = state()
				if now == Enum.GuiState.Press then
					return read():Lerp(ShopStyle.INK, 0.12)
				end
				return if now == Enum.GuiState.Hover then read():Lerp(ShopStyle.WHITE, 0.12) else read()
			end,
			BorderSizePixel = 0,
			ShopStyle.corner(radius),
			Style.buttonShade(),
			content :: any,
		}) :: any
	)
	return create("TextButton")(props)
end

-- A part of a page that scrolls up and down when what is in it is taller. Its scroll bar stands beside the cards, so make
-- it SCROLL_BAR wider than they need. (A controller selects the cards in it, not the part itself.)
function ShopStyle.scroller(props: { [any]: any }): Instance
	props.BackgroundTransparency = 1
	props.BorderSizePixel = 0
	props.Selectable = false
	props.ScrollBarThickness = 6
	props.ScrollBarImageColor3 = ShopStyle.NAVY
	props.ScrollBarImageTransparency = 0.35
	props.ScrollingDirection = Enum.ScrollingDirection.Y
	props.AutomaticCanvasSize = Enum.AutomaticSize.Y
	props.CanvasSize = UDim2.new()
	table.insert(
		props,
		create("UIPadding")({
			PaddingTop = UDim.new(0, ShopStyle.SCROLL_MARGIN),
			PaddingBottom = UDim.new(0, ShopStyle.SCROLL_MARGIN),
			PaddingLeft = UDim.new(0, ShopStyle.SCROLL_MARGIN),
			PaddingRight = UDim.new(0, ShopStyle.SCROLL_MARGIN + ShopStyle.SCROLL_BAR),
		})
	)
	return create("ScrollingFrame")(props)
end

-- A small red dot on a tab that has something the player can buy.
function ShopStyle.dot(props: { [any]: any }): Instance
	props.Name = "Dot"
	props.AnchorPoint = Vector2.new(0.5, 0.5)
	props.Size = UDim2.fromOffset(13, 13)
	props.BackgroundColor3 = ShopStyle.RED
	props.BorderSizePixel = 0
	table.insert(props, create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }))
	table.insert(props, ShopStyle.edge(ShopStyle.WHITE, 2.5))
	return create("Frame")(props)
end

-- A coin, `size` pixels across: a gold disc with a deeper middle. Set where it goes with the props.
function ShopStyle.coin(size: number, props: { [any]: any }): Instance
	props.Name = props.Name or "Coin"
	props.Size = UDim2.fromOffset(size, size)
	props.BackgroundColor3 = ShopStyle.GOLD
	props.BorderSizePixel = 0
	table.insert(props, create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }))
	table.insert(props, ShopStyle.edge(ShopStyle.BRASS, math.max(1.5, size / 13)))
	table.insert(
		props,
		create("Frame")({
			Name = "Middle",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.6, 0.6),
			BackgroundColor3 = Style.COIN_MIDDLE,
			BorderSizePixel = 0,
			create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
		})
	)
	return create("Frame")(props)
end

-- A small pill with words in it, as wide as they need: an item's rarity in its own colour, `height` pixels tall.
function ShopStyle.rarity(rarity: Catalogue.Rarity, height: () -> number, props: { [any]: any }): Instance
	local function side(): UDim
		return UDim.new(0, height() * 0.55)
	end
	props.Name = "Rarity"
	props.Size = function(): UDim2
		return UDim2.fromOffset(0, height())
	end
	props.AutomaticSize = Enum.AutomaticSize.X
	props.BackgroundColor3 = Catalogue.rarityColor(rarity)
	props.BorderSizePixel = 0
	table.insert(props, create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }))
	table.insert(props, create("UIPadding")({ PaddingLeft = side, PaddingRight = side }))
	table.insert(
		props,
		ShopStyle.text({
			Name = "Word",
			Size = UDim2.fromScale(0, 1),
			TextSize = function(): number
				return math.floor(height() * 0.72)
			end,
			Text = rarity,
		})
	)
	return create("Frame")(props)
end

-- A number of coins, with a coin in front of it.
function ShopStyle.amount(size: number, coins: number, color: Color3?): { Instance }
	return {
		ShopStyle.coin(size, { LayoutOrder = 1 }),
		ShopStyle.text({
			Name = "Amount",
			LayoutOrder = 2,
			Size = UDim2.fromOffset(0, size),
			TextSize = size,
			TextColor3 = color,
			Text = HudText.number(coins),
		}),
	}
end

-- A cross of two bars, or a plus sign, in the middle of its parent.
function ShopStyle.sign(kind: "Cross" | "Plus", length: number, thickness: number): { Instance }
	local bars: { Instance } = {}
	for index = 0, 1 do
		table.insert(
			bars,
			create("Frame")({
				Name = "Bar",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(length, thickness),
				Rotation = index * 90 + (if kind == "Cross" then 45 else 0),
				BackgroundColor3 = ShopStyle.WHITE,
				BorderSizePixel = 0,
				ShopStyle.corner(thickness / 3),
			})
		)
	end
	return bars
end

-- A tick (as in Style.tick, without its badge), in a frame `size` pixels across.
function ShopStyle.tick(size: number, color: Color3, props: { [any]: any }): Instance
	props.Name = "Tick"
	props.Size = UDim2.fromOffset(size, size)
	props.BackgroundTransparency = 1
	for _, bar in { { x = 0.27, y = 0.62, long = 0.42, turn = 45 }, { x = 0.6, y = 0.48, long = 0.78, turn = -52 } } do
		table.insert(
			props,
			create("Frame")({
				Name = "Bar",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(bar.x, bar.y),
				Size = UDim2.fromScale(bar.long, 0.2),
				Rotation = bar.turn,
				BackgroundColor3 = color,
				BorderSizePixel = 0,
				create("UICorner")({ CornerRadius = UDim.new(0.3, 0) }),
			})
		)
	end
	return create("Frame")(props)
end

-- A hibiscus flower with two leaves, about `size` pixels across. Set where its middle goes with the props.
function ShopStyle.flower(size: number, petals: Color3, props: { [any]: any }): Instance
	local function part(
		name: string,
		turn: number,
		out: number,
		long: number,
		wide: number,
		color: Color3,
		layer: number
	)
		local angle = math.rad(turn)
		table.insert(
			props,
			create("Frame")({
				Name = name,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5 + math.sin(angle) * out, 0.5 - math.cos(angle) * out),
				Size = UDim2.fromScale(wide, long),
				Rotation = turn,
				BackgroundColor3 = color,
				BorderSizePixel = 0,
				ZIndex = layer,
				create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
			})
		)
	end
	props.Name = "Flower"
	props.AnchorPoint = Vector2.new(0.5, 0.5)
	props.Size = UDim2.fromOffset(size, size)
	props.BackgroundTransparency = 1
	part("Leaf", 62, 0.46, 0.56, 0.28, ShopStyle.LEAF, 1)
	part("Leaf", 118, 0.44, 0.5, 0.25, ShopStyle.LEAF:Lerp(ShopStyle.NAVY, 0.2), 1)
	for petal = 0, 4 do
		part("Petal", petal * 72 - 14, 0.25, 0.5, 0.42, petals:Lerp(ShopStyle.WHITE, petal % 2 * 0.1), 2)
	end
	part("Middle", 0, 0, 0.2, 0.2, petals:Lerp(ShopStyle.INK, 0.35), 3)
	part("Stamen", 40, 0.16, 0.34, 0.07, ShopStyle.CREAM, 4)
	part("Pollen", 40, 0.32, 0.12, 0.12, ShopStyle.GOLD, 5)
	return create("Frame")(props)
end

-- A wavy line `width` pixels long with this many waves, `height` pixels from top to bottom.
function ShopStyle.wave(
	waves: number,
	height: number,
	thickness: number,
	color: Color3,
	props: { [any]: any }
): Instance
	local path = Instance.new("Path2D")
	path.Name = "Line"
	path.Color3 = color
	path.Thickness = thickness
	local points: { Path2DControlPoint } = {}
	-- A bend at the top and the bottom of each wave, with handles that make it round.
	local bends = waves * 2
	local step = 1 / bends
	local handle = step * 0.45
	for index = 0, bends do
		local y = if index % 2 == 0 then 0.85 else 0.15
		table.insert(
			points,
			Path2DControlPoint.new(
				UDim2.fromScale(index * step, y),
				UDim2.fromScale(-handle, 0),
				UDim2.fromScale(handle, 0)
			)
		)
	end
	path:SetControlPoints(points)
	props.Name = props.Name or "Wave"
	props.BackgroundTransparency = 1
	props.Size = props.Size or UDim2.new(1, 0, 0, height)
	table.insert(props, path)
	return create("Frame")(props)
end

return ShopStyle
