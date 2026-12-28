--!strict

-- The comic star of a hit effect and the comic word on it, drawn with plain frames and text, so they look the same
-- everywhere: on a hit in the world (HitEffects), on the cards of the shop and the Locker (ItemArt), and in the
-- Locker's preview (GlovePreview).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Style = require(script.Parent.Style)

local BurstArt = {}

-- How wide the word is, as a share of its star's width: a little wider, so a long word still reads.
BurstArt.WORD_WIDTH = 1.15

local function square(size: number, rotation: number, color: Color3, zIndex: number): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(size, size)
	frame.Rotation = rotation
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.ZIndex = zIndex
	return frame
end

-- The star: turned squares (two for eight points, more for more) with an edge, a fill and a middle in the hit effect's
-- colours. A rainbow star has a different colour on every square. It fills its parent; turn it with its Rotation.
function BurstArt.star(look: Catalogue.HitLook): Frame
	local star = Instance.new("Frame")
	star.Name = "Star"
	star.AnchorPoint = Vector2.new(0.5, 0.5)
	star.Position = UDim2.fromScale(0.5, 0.5)
	star.Size = UDim2.fromScale(1, 1)
	star.BackgroundTransparency = 1
	local squares = math.max(2, math.floor(look.points / 4))
	local step = 90 / squares
	for index = 0, squares - 1 do
		local rotation = index * step
		local fill = if look.rainbow then Color3.fromHSV(index / squares, 0.75, 1) else look.fill
		square(0.72, rotation, look.edge, 1).Parent = star
		square(0.62, rotation, fill, 2).Parent = star
		square(0.34, rotation + step / 2, look.core, 3).Parent = star
	end
	if look.accent or look.rainbow then
		for i = 1, 7 do
			local angle = i * math.pi * 2 / 7
			local bubble = look.accent == "Bubbles"
			local bit = square(
				if bubble then 0.105 else 0.065,
				i * 51,
				if look.rainbow then Color3.fromHSV(i / 7, 0.8, 1) else look.sparks,
				2
			)
			bit.Position = UDim2.fromScale(0.5 + 0.51 * math.cos(angle), 0.5 + 0.51 * math.sin(angle))
			if bubble then
				local edge = Instance.new("UICorner")
				edge.CornerRadius = UDim.new(1, 0)
				edge.Parent = bit
				local ring = Instance.new("UIStroke")
				ring.Color = look.core
				ring.Parent = bit
			elseif look.accent == "Ice" then
				bit.Size = UDim2.fromScale(0.037, 0.135)
				bit.Rotation = math.deg(angle) + 90
			else
				local bar = square(1, 45, bit.BackgroundColor3, 2)
				bar.Parent = bit
			end
			bit.Parent = star
		end
	end
	return star
end

-- The word, in capitals and the comic text set's colours, with an outline `outline` pixels thick. It lies across the
-- middle of its parent (a star), a little wider than it; turn it with its Rotation.
function BurstArt.word(text: string, look: Catalogue.ComicLook, outline: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = "Word"
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(BurstArt.WORD_WIDTH, 0.42)
	label.BackgroundTransparency = 1
	label.FontFace = Style.COMIC
	label.Text = string.upper(text)
	if look.light == "BOP!" then
		label.Font = Enum.Font.FredokaOne
	end
	if look.light == "MANGO!" then
		for _, s in { -1, 1 } do
			local leaf = square(0.1, s * 38, Color3.fromRGB(108, 210, 47), 4)
			leaf.Size = UDim2.fromScale(0.065, 0.32)
			leaf.Position = UDim2.fromScale(0.5 + 0.48 * s, 0.04)
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.5, 0)
			corner.Parent = leaf
			leaf.Parent = label
		end
	end
	label.TextColor3 = look.color
	label.TextScaled = true
	label.ZIndex = 4
	local stroke = Instance.new("UIStroke")
	stroke.Color = look.outline
	stroke.Thickness = outline
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = label
	return label
end

return BurstArt
