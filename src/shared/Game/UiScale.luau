--!strict

-- How big the HUD is drawn (adapted from Bombastic's UiScale). The HUD is laid out for a screen about 900 pixels tall,
-- and shrinks on shorter ones (small laptop windows, phones) so everything fits, but never below SMALLEST, so a button
-- stays big enough for a thumb; on a big monitor it grows a little, up to LARGEST.
local UiScale = {}

UiScale.DESIGN_HEIGHT = 900
UiScale.SMALLEST = 0.7
UiScale.LARGEST = 1.25

-- The scale for a screen that is `screenHeight` pixels tall. A screen of no height (not known yet) gets full size.
function UiScale.forHeight(screenHeight: number): number
	if screenHeight ~= screenHeight or screenHeight <= 0 then
		return 1
	end
	return math.clamp(screenHeight / UiScale.DESIGN_HEIGHT, UiScale.SMALLEST, UiScale.LARGEST)
end

-- Below this height, in the HUD's units, a screen is short: a phone held sideways. There the HUD keeps to the top row, so
-- the middle of the screen and the corners for the thumbs stay free. Tablets and computers are never short.
UiScale.SHORT = 570

-- Whether a HUD of `area` (its size in the HUD's units: the drawing area divided by the scale) is on a short screen.
function UiScale.isShort(area: Vector2): boolean
	return area.Y < UiScale.SHORT
end

-- A menu window (the Shop, the Locker) stays clear of the buttons on the left (and as far from the right edge, so it
-- stays in the middle) and a little away from the bottom, in the HUD's units. It stays below the banner at the top when
-- the screen has room for its full height there; on a shorter screen it goes over the banner to be as tall as it can.
UiScale.WINDOW_TOP = 80
UiScale.WINDOW_TOP_SHORT = 10
UiScale.WINDOW_BOTTOM = 10
UiScale.WINDOW_SIDES = 130

-- Where a menu window goes in a HUD of `area` (its size in the HUD's units: the drawing area divided by the scale): as
-- big as fits, up to `largest`. Returns its size and the height of its middle.
function UiScale.window(area: Vector2, largest: Vector2): (Vector2, number)
	local roomy = area.Y - UiScale.WINDOW_TOP - UiScale.WINDOW_BOTTOM >= largest.Y
	local top = if roomy then UiScale.WINDOW_TOP else UiScale.WINDOW_TOP_SHORT
	local room = area.Y - top - UiScale.WINDOW_BOTTOM
	local width = math.clamp(area.X - 2 * UiScale.WINDOW_SIDES, 0, largest.X)
	local height = math.clamp(room, 0, largest.Y)
	return Vector2.new(width, height), top + room / 2
end

return UiScale
