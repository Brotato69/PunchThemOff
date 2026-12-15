--!strict

-- When a character counts as touching the water, which puts them out.
local WaterRules = {}

-- How high a character's feet are, from the middle of their body (the HumanoidRootPart), its height, and the
-- Humanoid's hip height (how far the legs reach below the body).
function WaterRules.feetHeight(rootY: number, rootHeight: number, hipHeight: number): number
	return rootY - rootHeight / 2 - hipHeight
end

-- A character touches the water as soon as their feet are at or below its surface.
function WaterRules.touches(feetY: number, waterTop: number): boolean
	return feetY <= waterTop
end

return WaterRules
