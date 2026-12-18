--!strict

-- The look shared by every screen element: the font, the colours, and white text with a dark outline (readable on sand,
-- water and sky), rounded panels and buttons. A plain first version; the tropical comic-book look comes in stage 6.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Vide = require(ReplicatedStorage.Packages.Vide)

local create = Vide.create

local Style = {}

Style.FONT = Font.fromEnum(Enum.Font.FredokaOne)
Style.WHITE = Color3.new(1, 1, 1)
Style.OUTLINE = Color3.fromRGB(30, 36, 70)
Style.PANEL = Color3.fromRGB(30, 36, 70)
Style.RED = Color3.fromRGB(232, 64, 52)
Style.ORANGE = Color3.fromRGB(255, 160, 40)
Style.GREY = Color3.fromRGB(90, 100, 140)
Style.BLUE = Color3.fromRGB(40, 140, 230)
Style.GOLD = Color3.fromRGB(255, 196, 40)

-- White text with a dark outline. `StrokeThickness` in the props sets the outline's thickness.
function Style.text(props: { [any]: any }): Instance
	props.BackgroundTransparency = 1
	props.FontFace = Style.FONT
	props.TextColor3 = props.TextColor3 or Style.WHITE
	props.TextScaled = true
	table.insert(props, create("UIStroke")({ Color = Style.OUTLINE, Thickness = props.StrokeThickness or 2 }))
	props.StrokeThickness = nil
	return create("TextLabel")(props)
end

function Style.corner(radius: number): Instance
	return create("UICorner")({ CornerRadius = UDim.new(0, radius) })
end

function Style.button(props: { [any]: any }): Instance
	props.FontFace = Style.FONT
	props.TextColor3 = Style.WHITE
	props.TextScaled = true
	props.AutoButtonColor = true
	table.insert(props, Style.corner(12))
	table.insert(
		props,
		create("UIStroke")({ ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Style.OUTLINE, Thickness = 3 })
	)
	table.insert(props, create("UIPadding")({ PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }))
	return create("TextButton")(props)
end

return Style
