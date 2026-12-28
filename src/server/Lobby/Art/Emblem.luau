--!strict

-- The game's sign in the lobby: a flat white boxing glove. It is on the flags, on the shirts of the dummies and in the
-- ring where players appear.
local Shapes = require(script.Parent.Shapes)

local Emblem = {}

-- How thick it is, in studs.
local THICKNESS = 0.1

-- Makes the glove lying flat, its front up and its fist to the north, about 1.5 studs wide and 2 long. Waits while
-- Roblox works it out.
function Emblem.make(): PartOperation
	local function dot(x: number, z: number, diameter: number): BasePart
		return Shapes.disc(diameter, THICKNESS, Vector3.new(x, 0, z), Shapes.WHITE)
	end
	local function bar(x: number, z: number, width: number, length: number, turn: number, thick: number?): BasePart
		local frame = CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(turn), 0)
		return Shapes.block(Vector3.new(width, thick or THICKNESS, length), frame, Shapes.WHITE)
	end
	local fist = Shapes.join("Glove", {
		dot(0.02, -0.42, 1.06),
		dot(0.3, -0.36, 0.98),
		dot(0.26, 0, 0.92),
		bar(0.08, -0.1, 1.04, 0.72, 0),
		bar(0.14, 0.34, 0.86, 0.3, 0),
	})
	-- A narrow gap between the fist and the thumb.
	local open = Shapes.cut("Glove", fist, { bar(-0.42, -0.1, 0.1, 0.66, -4, 1), dot(-0.42, -0.42, 0.1) })
	return Shapes.join(
		"Glove",
		{
			open,
			dot(-0.62, -0.3, 0.4),
			bar(-0.62, -0.12, 0.4, 0.38, 0),
			dot(-0.6, 0.08, 0.44),
			bar(-0.4, 0.26, 0.5, 0.26, -24),
			-- The cuff.
			bar(0.12, 0.76, 1, 0.38, 0),
		} :: { BasePart }
	)
end

return Emblem
