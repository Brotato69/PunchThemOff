--!strict

-- The camera of the knockout replay, as plain geometry, so it can be tested. It stands beside the two players at the
-- punch, travels along with the one who flies off, and ends low over the water, past the place where they go in, looking
-- back at the platform, with the puncher still on it in the background. It never goes through the platform, as much of it
-- as there still is, or under the water. Where there is no room for it beside the splash, it looks down from above.
--
-- With the Screen shake switch off it is calm: it stays straight beside the player, and does not shake, zoom or tilt.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local ReplayRules = require(script.Parent.ReplayRules)

type Settings = Config.KnockoutReplaySettings

local ReplayCamera = {}

-- What there is to film.
export type Stage = {
	-- Where the middles of both players were at the hit, and where on the water the one who was hit went in.
	victim: Vector3,
	puncher: Vector3,
	landing: Vector3,
	-- How high and how low the bodies of the two reach then.
	highest: number,
	lowest: number,
	-- The width of the screen divided by its height, and which share of its height the picture has (bars hide the rest).
	aspect: number,
	share: number,
	calm: boolean,
	-- Whether there is nothing of the platform at this point, seen from above, or up to `room` studs beside it.
	isClear: (point: Vector3, room: number) -> boolean,
}

-- Where the camera stands and looks at the punch and at the splash. `way` is where the fall goes (flat), and `side` the
-- side of it the camera is on.
export type Path = {
	stage: Stage,
	way: Vector3,
	side: Vector3,
	punchEye: Vector3,
	punchLook: Vector3,
	splashEye: Vector3,
	splashLook: Vector3,
	-- The share of the fall after which it starts to go down (or up) to the splash.
	downFrom: number,
}

export type Shot = { cframe: CFrame, fieldOfView: number }

-- At the punch it shows this much above the higher one of the two (for a hat), and this much below the lower one.
local ABOVE = 0.9
local BELOW = 0.3
-- Below this height above the platform's top the camera has to be off the platform, this many studs from it.
local OFF_BELOW = 1.5
local OFF_ROOM = 2
-- When there is no room for the camera where it wants to be at the splash, it looks for a place this many degrees further
-- around it, and so on, up to this many degrees from where the fall goes.
local TURN = 12
local TURNED_MOST = 150
-- The latest share of the fall at which the camera starts to go down, and in how many steps it is looked for.
local LATEST_DOWN = 0.8
local DOWN_STEPS = 16
-- When the player who flies off is this many studs away from the punch, the camera looks at them alone; and from this many
-- studs before the splash it starts to look at where that will be.
local LEFT = 8
local NEAR = 12
-- How long it takes after the splash until it looks at nothing else, in seconds.
local SETTLE = 0.25
-- When the bars leave less than this share of the picture, as on a phone, it stands further back from the splash. And it
-- looks low enough to show the water this many studs in front of the splash above the lower bar.
local LEAST_SHARE = 0.7
local FOOT = 0.4

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

local function smooth(share: number): number
	local x = math.clamp(share, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Half of what a camera sees from top to bottom, one stud away.
local function halfHeight(fieldOfView: number): number
	return math.tan(math.rad(fieldOfView) / 2)
end

-- Where the camera is on its way from the punch to the splash. It goes down later than it goes sideways, see `downFrom`.
local function between(from: Vector3, to: Vector3, downFrom: number, fall: number): Vector3
	local along = from:Lerp(to, smooth(fall))
	local down = smooth((fall - downFrom) / (1 - downFrom))
	return Vector3.new(along.X, from.Y + (to.Y - from.Y) * down, along.Z)
end

-- After which share of the fall the camera has to start going down, so that it is past the edge of the platform before it
-- is as low as the platform. `to` is past the edge.
local function downAfter(from: Vector3, to: Vector3, isClear: (point: Vector3, room: number) -> boolean): number
	local lowest = Config.arena.center.Y + OFF_BELOW
	for step = 0, DOWN_STEPS do
		local downFrom = step / DOWN_STEPS * LATEST_DOWN
		local isFree = true
		for fall = 0, 1, 0.04 do
			local eye = between(from, to, downFrom, fall)
			if eye.Y < lowest and not isClear(eye, OFF_ROOM) then
				isFree = false
				break
			end
		end
		if isFree then
			return downFrom
		end
	end
	return LATEST_DOWN
end

-- Where to stand, `away` studs from the splash, to see the puncher beside it: this many degrees (as an angle in radians)
-- to the side of the way the player flew, seen from the splash. The puncher is `behind` studs behind the splash, and has to
-- show `apart` radians beside it. (The further to the side the camera stands, the further apart the two show.)
function ReplayCamera.angleFor(away: number, behind: number, apart: number): number
	local low, high = 0, math.pi / 2
	for _ = 1, 20 do
		local middle = (low + high) / 2
		local shown = middle - math.atan2(away * math.sin(middle), away * math.cos(middle) + behind)
		if shown < apart then
			low = middle
		else
			high = middle
		end
	end
	return low
end

function ReplayCamera.path(stage: Stage, settings: Settings): Path
	local arena = Config.arena
	local flight, punch = flat(stage.landing - stage.victim), flat(stage.victim - stage.puncher)
	local way = if flight.Magnitude > 1 then flight.Unit elseif punch.Magnitude > 0.1 then punch.Unit else Vector3.xAxis
	-- (On the side that is further from the middle of the platform, nothing gets in the way.)
	local side = Vector3.new(-way.Z, 0, way.X)
	if side:Dot(stage.landing - arena.center) < 0 then
		side = -side
	end

	-- Far enough from the punch to see both players, on a wide and on a narrow screen. (Further for somebody who is very
	-- tall, or up in the air.)
	local middle = (stage.victim + stage.puncher) / 2
	local top = math.max(middle.Y + settings.punchTall / 2, stage.highest + ABOVE)
	local bottom = math.min(middle.Y - settings.punchTall / 2, stage.lowest - BELOW)
	middle = Vector3.new(middle.X, (top + bottom) / 2, middle.Z)
	local half = halfHeight(settings.punchView)
	local distance = math.max(
		(punch.Magnitude / 2 + settings.punchRoom) / (half * stage.aspect),
		(top - bottom) / 2 / (half * stage.share)
	)
	local turn = if stage.calm then 0 else math.rad(settings.punchTurn)
	local punchEye = middle
		+ (side * math.cos(turn) + way * math.sin(turn)) * distance
		+ Vector3.yAxis * settings.punchHeight

	-- (A narrow screen sees less beside the splash, and a low one less above and below it.)
	local wide = math.max(1.5 / stage.aspect, LEAST_SHARE / stage.share, 1)
	local away = settings.landingAway * wide
	local ahead = if stage.calm
		then math.pi / 2
		else ReplayCamera.angleFor(
			away,
			flat(stage.landing - stage.puncher).Magnitude,
			math.atan(settings.puncherShare * halfHeight(settings.splashView) * stage.aspect)
		)
	-- (Always on the same side as at the punch, so it does not get in the way of the player.)
	local low: Vector3? = nil
	for step = 0, math.floor(TURNED_MOST / TURN) do
		for _, sign in { 1, -1 } do
			local angle = ahead + sign * step * math.rad(TURN)
			local place = stage.landing + (way * math.cos(angle) + side * math.sin(angle)) * away
			if low == nil and angle >= 0 and angle <= math.rad(TURNED_MOST) and stage.isClear(place, OFF_ROOM) then
				low = place + Vector3.yAxis * settings.landingHeight
			end
		end
	end
	local above = stage.landing
		+ (side * 4 - way * 2) * wide
		+ Vector3.yAxis * (arena.heightAboveWater + settings.holeHeight * wide)
	local splashEye = low or above
	local seen = halfHeight(settings.splashView) * away * stage.share
	local downFrom = if low ~= nil then downAfter(punchEye, low, stage.isClear) else 0
	return {
		stage = stage,
		way = way,
		side = side,
		punchEye = punchEye,
		punchLook = middle,
		splashEye = splashEye,
		splashLook = stage.landing + Vector3.yAxis * math.min(settings.landingLook, seen - FOOT),
		downFrom = downFrom,
	}
end

-- A shake that is strongest at first and gone after `seconds`: how far to the right and up it moves the camera.
local function shake(since: number, seconds: number, studs: number): Vector2
	if since < 0 or since >= seconds then
		return Vector2.zero
	end
	local strength = studs * (1 - since / seconds) ^ 2
	return Vector2.new(math.sin(since * 71 + 1.2), math.sin(since * 89 + 0.4)) * strength
end

-- Where the camera is when the film is `elapsed` seconds under way. `follow` is where the player who falls is then.
function ReplayCamera.at(path: Path, plan: ReplayRules.Plan, elapsed: number, follow: Vector3, settings: Settings): Shot
	local fall = math.clamp((elapsed - plan.hitAt) / (plan.landsAt - plan.hitAt), 0, 1)
	local eye = between(path.punchEye, path.splashEye, path.downFrom, fall)
	-- Before the hit it moves in on the punch.
	local before = math.clamp((plan.hitAt - elapsed) / math.max(plan.hitAt, 1e-3), 0, 1)
	eye += (path.punchEye - path.punchLook).Unit * (settings.pushIn * before * before)

	-- It looks at the punch, then at the player who flies off, and at the end at the splash.
	local stage = path.stage
	local left = (follow - stage.victim).Magnitude / LEFT
	local near = 1 - (follow - stage.landing).Magnitude / NEAR
	local look = path.punchLook
		:Lerp(follow, smooth(math.max(left, fall / 0.35)))
		:Lerp(path.splashLook, math.max(smooth(near), smooth((elapsed - plan.landsAt) / SETTLE)))
	local view = if fall < 0.5
		then settings.punchView + (settings.flightView - settings.punchView) * smooth(fall * 2)
		else settings.flightView + (settings.splashView - settings.flightView) * smooth(fall * 2 - 1)
	local cframe = CFrame.lookAt(eye, look)
	if stage.calm then
		return { cframe = cframe, fieldOfView = view }
	end

	local kick = (elapsed - plan.hitAt) / settings.kickSeconds
	if kick >= 0 and kick < 1 then
		view -= settings.kickDegrees * (1 - kick) ^ 2
	end
	local moved = shake(elapsed - plan.hitAt, settings.shakeSeconds, settings.shakeStuds)
		+ shake(elapsed - plan.landsAt, settings.shakeSeconds, settings.shakeStuds / 2)
	-- It leans over in the turn, towards where the player flies.
	local lean = if path.way:Dot(cframe.RightVector) > 0 then -1 else 1
	local tilt = math.rad(settings.tiltDegrees) * math.sin(math.pi * fall) * lean
	return {
		cframe = cframe * CFrame.new(moved.X, moved.Y, 0) * CFrame.Angles(0, 0, tilt),
		fieldOfView = view,
	}
end

-- Where a point shows in the picture, as shares of its width and height (0, 0 is the top left corner), and how far in
-- front of the camera it is (0 or less: behind it, and then it does not show).
function ReplayCamera.project(shot: Shot, aspect: number, point: Vector3): (Vector2, number)
	local seen = shot.cframe:PointToObjectSpace(point)
	local depth = -seen.Z
	if depth <= 0 then
		return Vector2.zero, depth
	end
	local half = halfHeight(shot.fieldOfView) * depth
	return Vector2.new(0.5 + seen.X / (half * aspect) / 2, 0.5 - seen.Y / half / 2), depth
end

-- How high something of one stud is in the picture at this depth, as a share of the picture's height.
function ReplayCamera.studShare(shot: Shot, depth: number): number
	return 1 / (2 * halfHeight(shot.fieldOfView) * math.max(depth, 0.1))
end

-- Where the edge of the sea is in the picture (as in `project`): the point of it straight ahead, and how many degrees the
-- line is turned, clockwise. `radius` is how far away that edge is.
function ReplayCamera.horizon(shot: Shot, aspect: number, radius: number): (Vector2, number)
	local arena = Config.arena
	local frame = shot.cframe
	local ahead = flat(frame.LookVector)
	local direction = if ahead.Magnitude > 1e-3 then ahead.Unit else flat(frame.UpVector).Unit
	local eye = frame.Position
	local edge = Vector3.new(eye.X, arena.center.Y - arena.heightAboveWater, eye.Z) + direction * radius
	local at = ReplayCamera.project(shot, aspect, edge)
	return at, math.deg(math.atan2(frame.RightVector.Y, frame.UpVector.Y))
end

return ReplayCamera
