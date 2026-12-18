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

return Style
