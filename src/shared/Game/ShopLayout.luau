--!strict

-- How the shop is laid out on a screen (the owner's Glove Bay design of 24 Dec 2026). On a big enough screen (a computer
-- or a tablet) the tabs stand in a column on the left. On a short or narrow one (a phone held sideways) they lie in a
-- strip under the title. Beside a category's cards is a panel that shows the chosen item, and where there is no room for
-- it, the item opens over the cards. Every size is in the HUD's own units (see UiScale). Plain sums, so every screen
-- can be tested.
local UiScale = require(script.Parent.UiScale)

export type Layout = {
	-- The window: its size and the height of its middle, and whether it lies over the HUD's buttons on the left (on a
	-- narrow screen) instead of beside them.
	size: Vector2,
	middle: number,
	covers: boolean,
	-- Whether the tabs stand in a column, and how wide that is (or how tall the strip is).
	column: boolean,
	tabs: number,
	-- The height of the title bar, the room between the light page and the window's edge, and the room inside the page.
	header: number,
	margin: number,
	padding: number,
	-- The room for what is on a page.
	page: Vector2,
	-- How wide the panel with the chosen item is, beside the cards. 0: there is no room for it.
	panel: number,
	-- The room between cards.
	gap: number,
}

type Shape = {
	header: number,
	tabs: number,
	margin: number,
	padding: number,
	panel: number,
	gap: number,
}

-- The window with its tabs in a column, and with its tabs in a strip.
local COLUMN: Shape = { header = 78, tabs = 188, margin = 10, padding = 16, panel = 272, gap = 14 }
local STRIP: Shape = { header = 60, tabs = 58, margin = 8, padding = 10, panel = 244, gap = 12 }
-- The smallest window whose tabs stand in a column.
local COLUMN_FROM = Vector2.new(860, 540)
-- The narrowest page with the panel beside the cards while the tabs lie in a strip.
local PANEL_FROM = 760
-- The window stays clear of the HUD's buttons on the left while that leaves it at least this wide. Otherwise it lies over
-- them, this far from the screen's edges.
local CLEAR_WIDTH = 880
local EDGE = 10

local ShopLayout = {
	-- The window's largest size.
	LARGEST = Vector2.new(1000, 620),
}

-- The layout for a HUD of `area` (its size in the HUD's units: the drawing area divided by the scale).
function ShopLayout.of(area: Vector2): Layout
	local beside = area.X - 2 * UiScale.WINDOW_SIDES
	local covers = beside < CLEAR_WIDTH
	local width = if covers then area.X - 2 * EDGE else beside
	-- (UiScale.window leaves room for the buttons on both sides, so it is given that much more.)
	local size, middle = UiScale.window(Vector2.new(width + 2 * UiScale.WINDOW_SIDES, area.Y), ShopLayout.LARGEST)
	local column = size.X >= COLUMN_FROM.X and size.Y >= COLUMN_FROM.Y
	local shape = if column then COLUMN else STRIP
	local beforePage = if column then Vector2.new(shape.tabs, 0) else Vector2.new(shape.margin, shape.tabs)
	local around = shape.margin + 2 * shape.padding
	local page = Vector2.new(
		math.max(0, size.X - beforePage.X - around),
		math.max(0, size.Y - shape.header - beforePage.Y - around)
	)
	return {
		size = size,
		middle = middle,
		covers = covers,
		column = column,
		tabs = shape.tabs,
		header = shape.header,
		margin = shape.margin,
		padding = shape.padding,
		page = page,
		panel = if column or page.X >= PANEL_FROM then shape.panel else 0,
		gap = shape.gap,
	}
end

-- How cards fill a row `width` wide: as many side by side as fit when none is narrower than `narrowest`, but no more than
-- `most`, and how wide each then is.
function ShopLayout.cards(width: number, narrowest: number, gap: number, most: number): (number, number)
	local columns = math.clamp(math.floor((width + gap) / (narrowest + gap)), 1, most)
	return columns, math.max(0, math.floor((width - (columns - 1) * gap) / columns))
end

-- How wide each tab of a strip `width` wide is, when these are the widths their names need: they fill the strip when they
-- fit in it, each a little wider in proportion; otherwise every tab keeps the width it needs, and the strip scrolls.
function ShopLayout.tabWidths(width: number, needed: { number }, gap: number): { number }
	local sum = 0
	for _, need in needed do
		sum += need
	end
	local room = width - (#needed - 1) * gap
	local grow = if sum > 0 then math.max(1, room / sum) else 1
	local widths: { number } = {}
	for index, need in needed do
		widths[index] = math.floor(need * grow)
	end
	return widths
end

return ShopLayout
