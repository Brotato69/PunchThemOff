--!strict

-- The shop's tabs. In a column on the left each has a picture and its name; in a strip under the title (on a phone) only
-- the name, and a strip that is too long for the screen can be swiped. The open tab is coral. A tab with something the
-- player can buy has a red dot.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local ShopLayout = require(ReplicatedStorage.Shared.Game.ShopLayout)
local Vide = require(ReplicatedStorage.Packages.Vide)
local ShopIcons = require(script.Parent.ShopIcons)
local ShopStyle = require(script.Parent.ShopStyle)

local create = Vide.create

-- The column: the room around the tabs and between them, the tallest a tab gets, and its picture and letters.
local COLUMN_EDGE, COLUMN_GAP = 12, 8
local COLUMN_TOP = 16
local TALLEST = 58
local ICON = 40
local COLUMN_LETTERS = 23
-- The strip: the room around and between the tabs, the room a name needs besides itself, and its letters.
local STRIP_EDGE, STRIP_GAP = 10, 8
local STRIP_ROOM = 26
local STRIP_LETTERS = 21

export type Tab = {
	id: string,
	name: string,
	-- Whether it has a dot.
	dot: () -> boolean,
}

export type Props = {
	tabs: { Tab },
	open: () -> string,
	choose: (id: string) -> (),
	layout: () -> ShopLayout.Layout,
}

local function button(props: Props, tab: Tab, content: { Instance }, place: { [any]: any }): Instance
	local function isOpen(): boolean
		return props.open() == tab.id
	end
	place.Name = tab.id
	place.Color = function(): Color3
		return if isOpen() then ShopStyle.CORAL else ShopStyle.MINT
	end
	place.Activated = function()
		props.choose(tab.id)
	end
	table.insert(place, content)
	table.insert(
		place,
		ShopStyle.edge(function(): Color3
			return if isOpen() then ShopStyle.CREAM else ShopStyle.LAGOON
		end, function(): number
			return if isOpen() then 3 else 1
		end)
	)
	table.insert(
		place,
		ShopStyle.dot({
			Position = UDim2.new(1, -7, 0, 6),
			ZIndex = 5,
			Visible = tab.dot,
		})
	)
	return ShopStyle.button(place)
end

local function nameColor(props: Props, tab: Tab): () -> Color3
	return function(): Color3
		return if props.open() == tab.id then ShopStyle.WHITE else ShopStyle.NAVY
	end
end

local function column(props: Props): Instance
	local tabs = props.tabs
	local buttons: { Instance } = {}
	for order, tab in tabs do
		local content: { Instance } = {
			create("Frame")({
				Name = "Picture",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 9, 0.5, 0),
				Size = UDim2.fromOffset(ICON, ICON),
				BackgroundTransparency = 1,
				ShopIcons.tab(tab.id, ICON),
			}),
			ShopStyle.text({
				Name = "Label",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, ICON + 18, 0.5, 0),
				Size = UDim2.new(1, -ICON - 26, 0, COLUMN_LETTERS),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = nameColor(props, tab),
				Text = tab.name,
			}),
		}
		table.insert(
			buttons,
			button(props, tab, content, {
				LayoutOrder = order,
				Size = function(): UDim2
					local layout = props.layout()
					local room = layout.size.Y - layout.header - COLUMN_TOP - COLUMN_EDGE - (#tabs - 1) * COLUMN_GAP
					return UDim2.new(1, -2 * COLUMN_EDGE, 0, math.min(TALLEST, math.floor(room / #tabs)))
				end,
			})
		)
	end
	return create("Frame")({
		Name = "Tabs",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		create("UIListLayout")({
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, COLUMN_GAP),
		}),
		create("UIPadding")({ PaddingTop = UDim.new(0, COLUMN_TOP) }),
		buttons,
	})
end

local function strip(props: Props): Instance
	local tabs = props.tabs
	-- How wide each name needs its tab to be.
	local needed: { number } = {}
	for index, tab in tabs do
		local size = TextService:GetTextSize(tab.name, STRIP_LETTERS, Enum.Font.FredokaOne, Vector2.new(1000, 100))
		needed[index] = math.ceil(size.X) + STRIP_ROOM
	end
	local widths = Vide.derive(function(): { number }
		return ShopLayout.tabWidths(props.layout().size.X - 2 * STRIP_EDGE, needed, STRIP_GAP)
	end)
	local buttons: { Instance } = {}
	local byTab: { [string]: GuiObject } = {}
	for order, tab in tabs do
		local content: { Instance } = {
			ShopStyle.text({
				Name = "Label",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.new(1, -8, 0, STRIP_LETTERS),
				TextColor3 = nameColor(props, tab),
				Text = tab.name,
			}),
		}
		local made = button(props, tab, content, {
			LayoutOrder = order,
			Size = function(): UDim2
				return UDim2.new(0, widths()[order], 1, 0)
			end,
		})
		byTab[tab.id] = made :: GuiObject
		table.insert(buttons, made)
	end
	local frame = create("ScrollingFrame")({
		Name = "Tabs",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Selectable = false,
		ScrollBarThickness = 0,
		ScrollBarImageTransparency = 1,
		ScrollingDirection = Enum.ScrollingDirection.X,
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		CanvasSize = UDim2.new(),
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, STRIP_GAP),
		}),
		create("UIPadding")({
			PaddingTop = UDim.new(0, 5),
			PaddingBottom = UDim.new(0, 5),
			PaddingLeft = UDim.new(0, STRIP_EDGE),
			PaddingRight = UDim.new(0, STRIP_EDGE),
		}),
		buttons,
	}) :: ScrollingFrame
	-- The open tab is brought into sight (the "+" on the coins opens the last one). After a moment, once the tabs have
	-- their places.
	Vide.effect(function()
		local open: GuiObject? = byTab[props.open()]
		if open == nil then
			return
		end
		local moving = task.defer(function()
			local middle = open.AbsolutePosition.X + open.AbsoluteSize.X / 2 - frame.AbsolutePosition.X
			local wanted = frame.CanvasPosition.X + middle - frame.AbsoluteSize.X / 2
			frame.CanvasPosition = Vector2.new(math.max(0, wanted), 0)
		end)
		Vide.cleanup(function()
			if coroutine.status(moving) == "suspended" then
				task.cancel(moving)
			end
		end)
	end)
	return frame
end

local function ShopNav(props: Props): any
	return Vide.switch(function(): boolean
		return props.layout().column
	end)({
		[true] = function(): Instance
			return column(props)
		end,
		[false] = function(): Instance
			return strip(props)
		end,
	})
end

return ShopNav
