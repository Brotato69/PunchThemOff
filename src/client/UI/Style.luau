--!strict

-- The look shared by every screen element, in a bright comic-book style: chunky headline letters (LuckiestGuy) for the
-- big words, a rounder font (FredokaOne) for the rest, white letters with a thick dark outline (readable on sand, water
-- and sky), and rounded panels and buttons with a thick dark edge and a light-to-dark shading, like a cartoon.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Vide = require(ReplicatedStorage.Packages.Vide)

local create = Vide.create

local Style = {}

Style.FONT = Font.fromEnum(Enum.Font.FredokaOne)
Style.COMIC = Font.fromEnum(Enum.Font.LuckiestGuy)
Style.WHITE = Color3.new(1, 1, 1)
Style.OUTLINE = Color3.fromRGB(30, 36, 70)
Style.PANEL = Color3.fromRGB(38, 52, 110)
Style.RED = Color3.fromRGB(232, 64, 52)
Style.ORANGE = Color3.fromRGB(255, 150, 40)
Style.GREY = Color3.fromRGB(110, 120, 160)
Style.BLUE = Color3.fromRGB(40, 140, 230)
Style.GREEN = Color3.fromRGB(70, 190, 90)
Style.GOLD = Color3.fromRGB(255, 196, 40)
Style.YELLOW = Color3.fromRGB(255, 226, 70)
Style.COIN_MIDDLE = Color3.fromRGB(235, 160, 20)
Style.XP = Color3.fromRGB(120, 200, 255)
Style.PURPLE = Color3.fromRGB(150, 84, 230)
Style.TEAL = Color3.fromRGB(30, 170, 160)

-- The cartoon shading: full colour at the top, a little darker at the bottom. It works on any background colour. Only
-- for frames: on a text label or a button it would shade the letters too.
function Style.shade(): Instance
	return create("UIGradient")({
		Rotation = 90,
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(196, 196, 196)),
	})
end

function Style.corner(radius: number): Instance
	return create("UICorner")({ CornerRadius = UDim.new(0, radius) })
end

-- The thick dark edge of a panel or button.
function Style.edge(thickness: number?): Instance
	return create("UIStroke")({
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Style.OUTLINE,
		Thickness = thickness or 3,
	})
end

-- White text with a dark outline. `StrokeThickness` in the props sets the outline's thickness, and `Comic = true`
-- uses the headline letters, always in capitals (the headline font's small letters look uneven).
function Style.text(props: { [any]: any }): Instance
	props.BackgroundTransparency = 1
	props.FontFace = if props.Comic == true then Style.COMIC else Style.FONT
	if props.Comic == true then
		local words = props.Text
		if type(words) == "string" then
			props.Text = string.upper(words)
		elseif type(words) == "function" then
			props.Text = function(): string
				return string.upper(words())
			end
		end
	end
	props.Comic = nil
	props.TextColor3 = props.TextColor3 or Style.WHITE
	props.TextScaled = true
	table.insert(
		props,
		create("UIStroke")({
			Color = Style.OUTLINE,
			Thickness = props.StrokeThickness or 2,
			LineJoinMode = Enum.LineJoinMode.Round,
		})
	)
	props.StrokeThickness = nil
	return create("TextLabel")(props)
end

-- A rounded, shaded panel with a dark edge. Set its colour with `BackgroundColor3`.
function Style.panel(props: { [any]: any }): Instance
	props.BackgroundColor3 = props.BackgroundColor3 or Style.PANEL
	props.BorderSizePixel = 0
	table.insert(props, Style.corner(props.Radius or 14))
	table.insert(props, Style.edge(props.EdgeThickness))
	table.insert(props, Style.shade())
	props.Radius = nil
	props.EdgeThickness = nil
	return create("Frame")(props)
end

-- A coin, `size` pixels across: a gold disc with a dark edge and a deeper gold middle. Set where it goes with the props.
function Style.coin(size: number, props: { [any]: any }): Instance
	props.Size = UDim2.fromOffset(size, size)
	props.BackgroundColor3 = Style.GOLD
	props.BorderSizePixel = 0
	table.insert(props, create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }))
	table.insert(props, create("UIStroke")({ Color = Style.OUTLINE, Thickness = math.max(1.5, size / 14) }))
	table.insert(
		props,
		create("Frame")({
			Name = "Middle",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.58, 0.58),
			BackgroundColor3 = Style.COIN_MIDDLE,
			BorderSizePixel = 0,
			create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
		})
	)
	return create("Frame")(props)
end

-- The small red dot with a "!" on a button that has something new or affordable behind it (as Bombastic's shop
-- alerts). Put it in a Style.button's props and set its `Visible`; it sits on the button's top right corner.
function Style.dot(props: { [any]: any }): Instance
	props.Name = props.Name or "Dot"
	props.AnchorPoint = Vector2.new(0.5, 0.5)
	-- (A Style.button keeps its contents 8 pixels from its sides and 4 from its top.)
	props.Position = props.Position or UDim2.new(1, 6, 0, -2)
	props.Size = UDim2.fromOffset(22, 22)
	props.BackgroundColor3 = Style.RED
	props.BorderSizePixel = 0
	table.insert(props, create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }))
	table.insert(props, create("UIStroke")({ Color = Style.OUTLINE, Thickness = 2 }))
	table.insert(
		props,
		Style.text({
			Position = UDim2.fromOffset(2, 2),
			Size = UDim2.new(1, -4, 1, -4),
			Comic = true,
			StrokeThickness = 1.5,
			Text = "!",
		})
	)
	return create("Frame")(props)
end

-- A green badge with a white tick, `size` pixels across, for something done or given. Set where it goes with the props.
function Style.tick(size: number, props: { [any]: any }): Instance
	props.Name = props.Name or "Tick"
	props.Size = UDim2.fromOffset(size, size)
	props.BackgroundColor3 = Style.GREEN
	props.BorderSizePixel = 0
	table.insert(props, create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }))
	table.insert(props, create("UIStroke")({ Color = Style.OUTLINE, Thickness = math.max(1.5, size / 12) }))
	-- The tick's short arm goes down to its point, the long one up from there.
	table.insert(
		props,
		create("Frame")({
			Name = "Short",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.34, 0.58),
			Size = UDim2.fromScale(0.3, 0.15),
			Rotation = 45,
			BackgroundColor3 = Style.WHITE,
			BorderSizePixel = 0,
		})
	)
	table.insert(
		props,
		create("Frame")({
			Name = "Long",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.58, 0.5),
			Size = UDim2.fromScale(0.5, 0.15),
			Rotation = -47,
			BackgroundColor3 = Style.WHITE,
			BorderSizePixel = 0,
		})
	)
	return create("Frame")(props)
end

function Style.button(props: { [any]: any }): Instance
	props.FontFace = Style.FONT
	props.TextColor3 = Style.WHITE
	props.TextScaled = true
	props.AutoButtonColor = true
	props.BorderSizePixel = 0
	table.insert(props, Style.corner(12))
	table.insert(props, Style.edge(3))
	table.insert(
		props,
		create("UIStroke")({ Color = Style.OUTLINE, Thickness = 2, LineJoinMode = Enum.LineJoinMode.Round })
	)
	table.insert(
		props,
		create("UIPadding")({
			PaddingLeft = UDim.new(0, 8),
			PaddingRight = UDim.new(0, 8),
			PaddingTop = UDim.new(0, 4),
			PaddingBottom = UDim.new(0, 4),
		})
	)
	return create("TextButton")(props)
end

-- A small green button with a "+", `size` pixels across, on a coin counter: it opens the shop's Robux tab. Set where it
-- goes and what it does (`Activated`) with the props.
function Style.plus(size: number, props: { [any]: any }): Instance
	props.Name = props.Name or "Plus"
	props.Size = UDim2.fromOffset(size, size)
	props.BackgroundColor3 = Style.GREEN
	props.BorderSizePixel = 0
	props.AutoButtonColor = true
	props.Text = ""
	table.insert(props, Style.corner(math.floor(size / 3)))
	table.insert(props, Style.edge(math.max(2, size / 14)))
	-- The sign is two bars (a letter's "+" comes out too small): first its dark outline, then the white bars over it.
	local outline = math.max(2, size / 12)
	for layer, look in { { color = Style.OUTLINE, grow = 2 * outline }, { color = Style.WHITE, grow = 0 } } do
		for _, share in { Vector2.new(0.6, 0.2), Vector2.new(0.2, 0.6) } do
			table.insert(
				props,
				create("Frame")({
					Name = "Sign",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.new(share.X, look.grow, share.Y, look.grow),
					BackgroundColor3 = look.color,
					BorderSizePixel = 0,
					ZIndex = layer,
					Style.corner(2),
				})
			)
		end
	end
	return create("TextButton")(props)
end

return Style
