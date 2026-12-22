--!strict

-- The glove clash, as plain numbers so the server (which moves the players) and every screen (which draws the pose) agree,
-- and the rules can be tested. When two gloves on their way out touch, each player in the clash hops straight back from
-- where the gloves met: a little way along the ground and a little up, still facing the clash, and lands on their feet.
-- During the hop both arms go up above the head and a little back, like a surprised "whoa!".
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local ClashRules = {}

-- Set on a character while it hops back from a clash, so every screen raises its arms (see the client's ClashPose).
ClashRules.HOP_ATTRIBUTE = "ClashHop"

export type Side = "Left" | "Right"

-- The way a player standing at `position` hops: along the ground, straight away from `middle`, where the gloves met. A
-- player standing right on it hops backwards from the way they face (`facing`).
function ClashRules.awayFrom(position: Vector3, middle: Vector3, facing: Vector3): Vector3
	local away = Vector3.new(position.X - middle.X, 0, position.Z - middle.Z)
	if away.Magnitude >= 1e-3 then
		return away.Unit
	end
	local flatFacing = Vector3.new(facing.X, 0, facing.Z)
	if flatFacing.Magnitude < 1e-3 then
		-- Facing straight up or down: counts as facing -Z, so backwards is +Z.
		return Vector3.zAxis
	end
	return -flatFacing.Unit
end

-- Where a hop that started at `start`, going `away`, is `elapsed` seconds in: evenly along the ground, and up and down
-- again in an arc that is `clashHopHeight` high in the middle. It ends `clashHopDistance` away, as high as it started.
function ClashRules.hopPosition(start: Vector3, away: Vector3, elapsed: number, glove: Config.GloveSettings): Vector3
	local progress = if glove.clashHopSeconds > 0 then math.clamp(elapsed / glove.clashHopSeconds, 0, 1) else 1
	local rise = 4 * glove.clashHopHeight * progress * (1 - progress)
	return start + away * (glove.clashHopDistance * progress) + Vector3.yAxis * rise
end

-- How fast a hop going `away` is moving as it ends: still away from the clash, and coming down. A player who hopped
-- off the platform falls on from there, in the same arc.
function ClashRules.hopEndVelocity(away: Vector3, glove: Config.GloveSettings): Vector3
	if glove.clashHopSeconds <= 0 then
		return Vector3.zero
	end
	local along = away * (glove.clashHopDistance / glove.clashHopSeconds)
	local down = Vector3.yAxis * (4 * glove.clashHopHeight / glove.clashHopSeconds)
	return along - down
end

-- How much of the arms-up pose shows (0 = none, 1 = all of it) `step` seconds after it showed `weight`: it comes
-- quickly while the player hops (`hopping`), and goes a little slower once they have landed.
function ClashRules.poseWeight(weight: number, step: number, hopping: boolean, effects: Config.EffectSettings): number
	if hopping then
		if effects.clashPoseInSeconds <= 0 then
			return 1
		end
		return math.min(weight + step / effects.clashPoseInSeconds, 1)
	end
	if effects.clashPoseOutSeconds <= 0 then
		return 0
	end
	return math.max(weight - step / effects.clashPoseOutSeconds, 0)
end

-- The turn that takes one arm of the arms-up pose from hanging down to raised, seen from the upper body (+X is the
-- body's right, +Y up, -Z ahead): first up over the front to above the head and a little back, then out to its side.
-- `share` (0 to 1) is how far along the way the arm is: the angles grow with it, so the arm swings up over the front.
function ClashRules.armsUpTurn(side: Side, effects: Config.EffectSettings, share: number): CFrame
	local up = CFrame.Angles(math.rad(effects.clashArmsUpDegrees * share), 0, 0)
	local out = math.rad(effects.clashArmsOutDegrees * share)
	-- Turning about the forward axis: the right arm leans out to +X, the left one to -X.
	local spread = CFrame.Angles(0, 0, if side == "Right" then -out else out)
	return spread * up
end

-- The same turn for a shoulder joint, as a joint transform. `jointFrame` is where the joint sits on the upper body and
-- how it is turned (a Motor6D's C0, or an AnimationConstraint's first attachment), which differs between body types;
-- the turn seen from the body is the same for all of them. Only the turn counts: the arm stays in its shoulder.
function ClashRules.armsUpTransform(
	jointFrame: CFrame,
	side: Side,
	effects: Config.EffectSettings,
	share: number
): CFrame
	local frameTurn = jointFrame.Rotation
	return frameTurn:Inverse() * ClashRules.armsUpTurn(side, effects, share) * frameTurn
end

-- What a shoulder joint's transform is while `weight` of the arms-up pose shows: 0 is just what the animation shows
-- (`animated`), 1 the whole pose, whatever the animation does. In between, the arm swings up over the front, carrying
-- less and less of the animation with it.
function ClashRules.blendArm(
	animated: CFrame,
	jointFrame: CFrame,
	side: Side,
	weight: number,
	effects: Config.EffectSettings
): CFrame
	if weight <= 0 then
		return animated
	end
	local share = math.min(weight, 1)
	local raised = ClashRules.armsUpTransform(jointFrame, side, effects, share)
	return (raised * animated):Lerp(raised, share)
end

return ClashRules
