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

return UiScale
