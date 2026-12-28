--!strict

-- Where the payout card goes on a screen, and how big it is drawn. On a computer or a tablet it is a tall card on the
-- right, with the payout's lines between the title and the totals. On a short screen (a phone held sideways) it is a low
-- one with the lines beside the totals, at the bottom: between the menu buttons on the left and the punch and jump buttons
-- on the right. Every size is in the HUD's own units (see UiScale). Plain sums, so every screen can be tested.
local UiScale = require(script.Parent.UiScale)

export type Layout = {
	-- Whether it is the low card.
	low: boolean,
	-- Its size, where its middle goes, and how much smaller than that size it is drawn to fit.
	size: Vector2,
	middle: Vector2,
	scale: number,
}

local PayoutLayout = {
	-- The height of a line, and the room for the title above the lines and for the totals below them.
	LINE = 28,
	HEAD = 82,
	FOOT = 88,
	-- On a low card: how wide the part with the title and the totals is, and the room above and below the lines.
	SUMMARY = 290,
	LINES_EDGE = 15,
}

local TALL_WIDTH = 330
local LOW_WIDTH = 500
-- The room to the right edge of the screen, and at least to its bottom.
local RIGHT, UNDER = 14, 6
-- A tall card's middle is this far down the screen, where there is room for that.
local DOWN = 0.6
-- On a short screen: the room the menu buttons take on the left, and the punch and jump buttons on the right.
local MENUS, THUMB = 162, 275
-- It is never drawn smaller than this.
local SMALLEST = 0.5

-- The layout of a card with this many `lines` in a HUD of `area` (its size in the HUD's units). It stays below `above`, and
-- a tall card also stays above the lowest `under` units (the punch and jump buttons on a tablet).
function PayoutLayout.of(area: Vector2, above: number, under: number, lines: number): Layout
	local rows = lines * PayoutLayout.LINE
	if UiScale.isShort(area) then
		local height = math.max(PayoutLayout.HEAD + PayoutLayout.FOOT, rows + 2 * PayoutLayout.LINES_EDGE)
		local room = Vector2.new(area.X - MENUS - THUMB, area.Y - above - UNDER)
		local scale = math.clamp(math.min(room.X / LOW_WIDTH, room.Y / height), SMALLEST, 1)
		return {
			low = true,
			size = Vector2.new(LOW_WIDTH, height),
			middle = Vector2.new(MENUS + room.X / 2, area.Y - UNDER - height * scale / 2),
			scale = scale,
		}
	end
	local height = PayoutLayout.HEAD + rows + PayoutLayout.FOOT
	local bottom = area.Y - math.max(UNDER, under)
	local scale = math.clamp((bottom - above) / height, SMALLEST, 1)
	local half = Vector2.new(TALL_WIDTH, height) * scale / 2
	return {
		low = false,
		size = Vector2.new(TALL_WIDTH, height),
		middle = Vector2.new(
			area.X - RIGHT - half.X,
			math.max(above + half.Y, math.min(DOWN * area.Y, bottom - half.Y))
		),
		scale = scale,
	}
end

return PayoutLayout
