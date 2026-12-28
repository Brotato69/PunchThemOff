--!strict
-- Proposed starting tuning: first successful practice punch gives a small one-time reward.
local FirstPunchRules = {}
FirstPunchRules.REWARD = 25 -- set to 0 to disable the bonus, without changing completion
FirstPunchRules.FLIGHT_SECONDS = 0.55
FirstPunchRules.RESET_SECONDS = 0.65
FirstPunchRules.ARC_HEIGHT = 4

function FirstPunchRules.inside(frame: CFrame, size: Vector3, position: Vector3): boolean
	local p = frame:PointToObjectSpace(position)
	local half = size / 2
	return math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z
end

function FirstPunchRules.flight(from: Vector3, to: Vector3, elapsed: number): (Vector3, number)
	local t = math.clamp(elapsed / FirstPunchRules.FLIGHT_SECONDS, 0, 1)
	return from:Lerp(to, t) + Vector3.yAxis * (FirstPunchRules.ARC_HEIGHT * 4 * t * (1 - t)), t
end

return FirstPunchRules
