--!strict

-- The colour of the damage percentage over a body's head: white with no damage, yellow after one punch, orange after
-- two and red after three (from about 100%, when the next punch throws them off from anywhere), blending in between. It
-- follows the punch count, so it stays right if the damage per punch is tuned.
local DamageTag = {}

local WHITE = Color3.fromRGB(255, 255, 255)
local YELLOW = Color3.fromRGB(255, 232, 90)
local ORANGE = Color3.fromRGB(255, 150, 40)
local RED = Color3.fromRGB(235, 45, 40)

-- The colours after 0, 1, 2 and 3 punches.
DamageTag.COLORS = { WHITE, YELLOW, ORANGE, RED }

-- The colour for this much damage, when one punch does `perPunch`.
function DamageTag.color(damage: number, perPunch: number): Color3
	if damage ~= damage or damage <= 0 or perPunch <= 0 then
		return WHITE
	end
	local punches = damage / perPunch
	local last = #DamageTag.COLORS
	if punches >= last - 1 then
		return DamageTag.COLORS[last]
	end
	local below = math.floor(punches)
	local from = DamageTag.COLORS[below + 1]
	local to = DamageTag.COLORS[below + 2]
	return from:Lerp(to, punches - below)
end

return DamageTag
