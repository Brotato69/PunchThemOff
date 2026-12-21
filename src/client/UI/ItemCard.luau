--!strict

-- One card in the coin shop or the Locker: the item's picture on a glow in its rarity's colour (grey, blue, purple or
-- gold), its rarity and its name, and at the bottom a button or a few words that the window gives it. A red NEW badge
-- shows on an item the player has not looked at yet, and a padlock on one they do not own.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Vide = require(ReplicatedStorage.Packages.Vide)
local ItemArt = require(script.Parent.ItemArt)
local Style = require(script.Parent.Style)

local create = Vide.create

local ItemCard = {}

-- A card's size, and the size of its picture, in pixels.
ItemCard.SIZE = Vector2.new(132, 180)
local PICTURE = 80
local PICTURE_TOP = 24
local FOOTER_HEIGHT = 34

export type Props = {
	-- The item, or nil for the "None" card of a slot that can be empty.
	item: Catalogue.Item?,
	layoutOrder: () -> number,
	-- The button or the words at the bottom of the card.
	footer: Instance,
	isNew: (() -> boolean)?,
	locked: (() -> boolean)?,
	-- Whether the card has a gold edge (the item shown in the Locker's preview).
	chosen: (() -> boolean)?,
	-- What pressing the card anywhere does. A card without it cannot be pressed (only its button can).
	onPress: (() -> ())?,
}

local function never(): boolean
	return false
end

-- A padlock in the bottom right corner of its parent (a card's picture, or a Battle Pass reward).
function ItemCard.padlock(): Instance
	return create("Frame")({
		Name = "Padlock",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.fromScale(0.36, 0.42),
		BackgroundTransparency = 1,
		create("Frame")({
			Name = "Shackle",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0.02),
			Size = UDim2.fromScale(0.62, 0.6),
			BackgroundTransparency = 1,
			create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
			create("UIStroke")({ Color = Style.GREY, Thickness = 3 }),
		}),
		create("Frame")({
			Name = "Body",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 1),
			Size = UDim2.fromScale(1, 0.6),
			BackgroundColor3 = Style.GOLD,
			BorderSizePixel = 0,
			ZIndex = 2,
			Style.corner(4),
			Style.edge(2),
		}),
	})
end

function ItemCard.new(props: Props): Instance
	local item = props.item
	local rarity = if item ~= nil then Catalogue.rarityColor(item.rarity) else Style.GREY
	local chosen = props.chosen or never
	local locked = props.locked or never
	local onPress = props.onPress
	return create("TextButton")({
		Name = if item ~= nil then item.id else "None",
		LayoutOrder = props.layoutOrder,
		Size = UDim2.fromOffset(ItemCard.SIZE.X, ItemCard.SIZE.Y),
		BackgroundColor3 = rarity:Lerp(Style.PANEL, 0.72),
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Selectable = onPress ~= nil,
		Text = "",
		Activated = function()
			if onPress ~= nil then
				onPress()
			end
		end,
		Style.corner(12),
		create("UIStroke")({
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = function(): Color3
				return if chosen() then Style.GOLD else Style.OUTLINE
			end,
			Thickness = function(): number
				return if chosen() then 4 else 3
			end,
		}),
		Style.shade(),
		Style.text({
			Name = "Rarity",
			Position = UDim2.fromOffset(8, 5),
			Size = UDim2.new(1, -16, 0, 16),
			StrokeThickness = 1.5,
			TextColor3 = rarity,
			Text = if item ~= nil then string.upper(item.rarity) else "",
		}),
		create("Frame")({
			Name = "Glow",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, PICTURE_TOP),
			Size = UDim2.fromOffset(PICTURE, PICTURE),
			BackgroundColor3 = rarity,
			BackgroundTransparency = 0.6,
			BorderSizePixel = 0,
			create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
		}),
		create("Frame")({
			Name = "Picture",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, PICTURE_TOP + 6),
			Size = UDim2.fromOffset(PICTURE - 12, PICTURE - 12),
			BackgroundTransparency = 1,
			ItemArt.draw(item, PICTURE - 12),
		}),
		-- Not owned: the picture is dimmed and a padlock shows.
		create("Frame")({
			Name = "Locked",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, PICTURE_TOP),
			Size = UDim2.fromOffset(PICTURE, PICTURE),
			BackgroundColor3 = Style.OUTLINE,
			BackgroundTransparency = 0.45,
			BorderSizePixel = 0,
			Visible = locked,
			create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
			ItemCard.padlock(),
		}),
		Style.text({
			Name = "ItemName",
			Position = UDim2.fromOffset(6, PICTURE_TOP + PICTURE + 4),
			Size = UDim2.new(1, -12, 0, 22),
			StrokeThickness = 1.5,
			Text = if item ~= nil then item.name else "None",
		}),
		create("Frame")({
			Name = "Footer",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -8),
			Size = UDim2.new(1, -16, 0, FOOTER_HEIGHT),
			BackgroundTransparency = 1,
			props.footer,
		}),
		-- A sticker on the top left corner, a little tilted.
		Style.panel({
			Name = "New",
			Position = UDim2.fromOffset(-10, -12),
			Size = UDim2.fromOffset(44, 19),
			Rotation = -10,
			BackgroundColor3 = Style.RED,
			Radius = 9,
			EdgeThickness = 2,
			Visible = props.isNew or never,
			Style.text({
				Position = UDim2.fromOffset(4, 2),
				Size = UDim2.new(1, -8, 1, -4),
				Comic = true,
				StrokeThickness = 1.5,
				Text = "New",
			}),
		}),
	})
end

return ItemCard
