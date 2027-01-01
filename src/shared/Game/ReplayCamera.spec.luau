--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaLayout = require(ReplicatedStorage.Shared.Game.ArenaLayout)
local Config = require(ReplicatedStorage.Shared.Config)
local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local KnockRules = require(ReplicatedStorage.Shared.Game.KnockRules)
local ReplayCamera = require(script.Parent.ReplayCamera)
local ReplayRules = require(script.Parent.ReplayRules)

local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local settings = Config.knockoutReplay
local arena = Config.arena
local GRAVITY = 196.2
-- How high the middle of a player is above the floor, and the top of their head above that.
local MIDDLE = 3
local HEAD = 2.4
local WATER = arena.center.Y - arena.heightAboveWater
local WIDE, TABLET, PHONE = 16 / 9, 4 / 3, 19.5 / 9
-- How much of the picture is not behind a bar on these screens.
local SHARES = { [WIDE] = 0.84, [TABLET] = 0.86, [PHONE] = 0.62 }

type Fall = {
	victim: Vector3,
	puncher: Vector3,
	landing: Vector3,
	seconds: number,
	at: (moment: number) -> Vector3,
}

-- A player at `from` (seen from the middle of the platform) who is punched off in this direction, by somebody `gap` studs
-- away, with this much damage after it.
local function fallOf(from: Vector3, direction: Vector3, gap: number, damage: number): Fall
	local victim = arena.center + from + Vector3.yAxis * MIDDLE
	local impulse = KnockRules.impulse(direction, damage, Config.knockback)
	-- Until their middle is a stud above the water.
	local drop = MIDDLE + arena.heightAboveWater - 1
	local seconds = (impulse.Y + math.sqrt(impulse.Y ^ 2 + 2 * GRAVITY * drop)) / GRAVITY
	local function at(moment: number): Vector3
		local t = math.clamp(moment, 0, seconds)
		return victim + impulse * t - Vector3.yAxis * GRAVITY / 2 * t * t
	end
	local finish = at(seconds)
	return {
		victim = victim,
		puncher = victim - direction.Unit * gap,
		landing = Vector3.new(finish.X, WATER, finish.Z),
		seconds = seconds,
		at = at,
	}
end

local function eachFall(check: (fall: Fall) -> ())
	for angle = 0, 345, 15 do
		local out = Vector3.new(math.cos(math.rad(angle)), 0, math.sin(math.rad(angle)))
		for _, turn in { -50, 0, 50 } do
			local direction = CFrame.Angles(0, math.rad(turn), 0):VectorToWorldSpace(out)
			for _, damage in { 33, 66, 99, 165 } do
				for _, gap in { 3, 10 } do
					check(fallOf(out * 29, direction, gap, damage))
				end
			end
		end
	end
end

-- How far a point is outside a platform that is `across` studs wide, seen from above (below 0: over it).
local function outside(point: Vector3, across: number): number
	local furthest = -math.huge
	for side = 1, ArenaLayout.SIDES do
		local axis = ArenaLayout.sideAxes(side)
		furthest = math.max(furthest, (point - arena.center):Dot(axis) - across / 2)
	end
	return furthest
end

-- The whole platform.
local function isClear(point: Vector3, room: number): boolean
	return outside(point, arena.across) >= room
end

local function pathOf(
	fall: Fall,
	aspect: number,
	calm: boolean?,
	clear: ((point: Vector3, room: number) -> boolean)?
): ReplayCamera.Path
	return ReplayCamera.path({
		victim = fall.victim,
		puncher = fall.puncher,
		landing = fall.landing,
		highest = math.max(fall.victim.Y, fall.puncher.Y) + HEAD,
		lowest = math.min(fall.victim.Y, fall.puncher.Y) - MIDDLE,
		aspect = aspect,
		share = SHARES[aspect],
		calm = calm == true,
		isClear = clear or isClear,
	}, settings)
end

local function shotAt(path: ReplayCamera.Path, plan: ReplayRules.Plan, fall: Fall, elapsed: number): ReplayCamera.Shot
	local moment = ReplayRules.momentAt(plan, elapsed, settings)
	return ReplayCamera.at(path, plan, elapsed, fall.at(moment), settings)
end

local function isShown(shot: ReplayCamera.Shot, aspect: number, point: Vector3, room: number): boolean
	local at, depth = ReplayCamera.project(shot, aspect, point)
	return depth > 0 and at.X > room and at.X < 1 - room and at.Y > room and at.Y < 1 - room
end

-- (These look at thousands of pictures, so each test counts what is wrong and expects it to be nothing at the end.)
describe("ReplayCamera", function()
	it("shows both players at the punch, on wide and narrow screens", function()
		local missed = 0
		eachFall(function(fall)
			local plan = ReplayRules.plan(1, fall.seconds, settings)
			for _, aspect in { WIDE, TABLET, PHONE } do
				local shot = shotAt(pathOf(fall, aspect), plan, fall, plan.hitAt - 0.01)
				for _, player in { fall.victim, fall.puncher } do
					if
						not isShown(shot, aspect, player, 0.08)
						or not isShown(shot, aspect, player + Vector3.yAxis * HEAD, 0.04)
						or not isShown(shot, aspect, player - Vector3.yAxis * 2.8, 0.04)
					then
						missed += 1
					end
				end
			end
		end)
		expect(missed).toBe(0)
	end)

	it("shows all of somebody who is very tall, and of somebody who is hit up in the air", function()
		local floor = arena.center.Y
		-- (How high the middle, the head and the feet of each of them are above the platform, the one who is hit first.)
		local pairs: { { { number } } } = {
			{ { 5, 9.5, 0 }, { 2, 3.6, 0 } },
			{ { 2, 3.6, 0 }, { 5, 9.5, 0 } },
			{ { 5, 9.5, 0 }, { 5, 9.5, 0 } },
			{ { 7, 9.4, 4 }, { 3, 5.4, 0 } },
			{ { -1, 1.4, -4 }, { 3, 5.4, 0 } },
		}
		for _, two in pairs do
			local fall = fallOf(Vector3.new(29, 0, 0), Vector3.xAxis, 6, 66)
			fall.victim = Vector3.new(fall.victim.X, floor + two[1][1], fall.victim.Z)
			fall.puncher = Vector3.new(fall.puncher.X, floor + two[2][1], fall.puncher.Z)
			local plan = ReplayRules.plan(1, fall.seconds, settings)
			for _, aspect in { WIDE, TABLET, PHONE } do
				local path = ReplayCamera.path({
					victim = fall.victim,
					puncher = fall.puncher,
					landing = fall.landing,
					highest = floor + math.max(two[1][2], two[2][2]),
					lowest = floor + math.min(two[1][3], two[2][3]),
					aspect = aspect,
					share = SHARES[aspect],
					calm = false,
					isClear = isClear,
				}, settings)
				local shot = ReplayCamera.at(path, plan, plan.hitAt - 0.01, fall.victim, settings)
				-- (Between the bars.)
				local bar = (1 - SHARES[aspect]) / 2
				for index, at in { fall.victim, fall.puncher } do
					for _, height in two[index] do
						local point = Vector3.new(at.X, floor + height, at.Z)
						expect(isShown(shot, aspect, point, bar)).toBe(true)
					end
				end
			end
		end
	end)

	it("stands as close to everyone else, however they stand", function()
		local fall = fallOf(Vector3.new(29, 0, 0), Vector3.xAxis, 6, 66)
		local upright = pathOf(fall, WIDE).punchEye
		local stage = table.clone(pathOf(fall, WIDE).stage)
		stage.highest -= 1.5
		stage.lowest += 0.5
		expect((ReplayCamera.path(stage, settings).punchEye - upright).Magnitude < 1e-4).toBe(true)
	end)

	it("sees the punch from the side", function()
		local most = 0
		eachFall(function(fall)
			local path = pathOf(fall, WIDE)
			local look = path.punchLook - path.punchEye
			local across = Vector3.new(look.X, 0, look.Z).Unit:Dot((fall.victim - fall.puncher).Unit)
			most = math.max(most, math.abs(across))
		end)
		expect(most < math.sin(math.rad(settings.punchTurn + 2))).toBe(true)
	end)

	it("never loses the player who falls, and shows the splash", function()
		local lost, unseen = 0, 0
		eachFall(function(fall)
			local plan = ReplayRules.plan(1, fall.seconds, settings)
			for _, aspect in { WIDE, TABLET, PHONE } do
				local path = pathOf(fall, aspect)
				for step = 0, 40 do
					local elapsed = plan.total * step / 40
					local place = fall.at(ReplayRules.momentAt(plan, elapsed, settings))
					if not isShown(shotAt(path, plan, fall, elapsed), aspect, place, 0.05) then
						lost += 1
					end
				end
				-- (Between the bars.)
				local last, bar = shotAt(path, plan, fall, plan.total), (1 - SHARES[aspect]) / 2
				if
					not isShown(last, aspect, fall.landing, bar)
					or not isShown(last, aspect, fall.landing + Vector3.yAxis * 7, bar)
				then
					unseen += 1
				end
			end
		end)
		expect(lost).toBe(0)
		expect(unseen).toBe(0)
	end)

	it("looks back at the puncher from the splash", function()
		-- (After a punch straight off the platform.)
		for _, aspect in { WIDE, TABLET, PHONE } do
			for _, damage in { 33, 66, 99, 132 } do
				for _, gap in { 5, 10 } do
					local fall = fallOf(Vector3.new(29, 0, 0), Vector3.xAxis, gap, damage)
					local plan = ReplayRules.plan(1, fall.seconds, settings)
					local shot = shotAt(pathOf(fall, aspect), plan, fall, plan.total)
					expect(isShown(shot, aspect, fall.puncher, 0.075)).toBe(true)
				end
			end
		end
	end)

	it("never goes under the water, through the platform or too close to the player", function()
		local low, inside, close = 0, 0, 0
		eachFall(function(fall)
			local plan = ReplayRules.plan(1, fall.seconds, settings)
			for _, aspect in { WIDE, TABLET } do
				local path = pathOf(fall, aspect)
				for step = 0, 60 do
					local elapsed = plan.total * step / 60
					local eye = shotAt(path, plan, fall, elapsed).cframe.Position
					local place = fall.at(ReplayRules.momentAt(plan, elapsed, settings))
					low += if eye.Y < WATER + 1 then 1 else 0
					inside += if eye.Y < arena.center.Y + 1 and not isClear(eye, 1) then 1 else 0
					close += if (eye - place).Magnitude < 6 then 1 else 0
				end
			end
		end)
		expect(low).toBe(0)
		expect(inside).toBe(0)
		expect(close).toBe(0)
	end)

	it("moves without jumps", function()
		local jumps, turns = 0, 0
		eachFall(function(fall)
			local plan = ReplayRules.plan(1, fall.seconds, settings)
			local path = pathOf(fall, WIDE, true)
			-- (A harder punch throws further, so the camera has to go and turn faster too.)
			local far = (fall.landing - fall.victim).Magnitude
			local most, widest = 0.05 + far * 0.002, math.rad(2 + far * 0.065)
			-- (It starts moving behind the closed stripes.)
			local before, last = shotAt(path, plan, fall, 0).cframe, shotAt(path, plan, fall, 1 / 60).cframe
			for step = 2, 192 do
				local now = shotAt(path, plan, fall, step / 60).cframe
				local change = (now.Position - last.Position) - (last.Position - before.Position)
				jumps += if change.Magnitude > most then 1 else 0
				turns += if now.LookVector:Dot(last.LookVector) < math.cos(widest) then 1 else 0
				before, last = last, now
			end
		end)
		expect(jumps).toBe(0)
		expect(turns).toBe(0)
	end)

	it("ends low over the water too when only the middle of the platform is left", function()
		local ring = arena.across / arena.rings
		for left = 1, arena.rings - 1 do
			local across = left * ring
			for angle = 0, 345, 15 do
				local out = Vector3.new(math.cos(math.rad(angle)), 0, math.sin(math.rad(angle)))
				local fall = fallOf(out * (across / 2 - 3), out, 6, 33)
				local plan = ReplayRules.plan(1, fall.seconds, settings)
				local path = pathOf(fall, WIDE, false, function(point: Vector3, room: number): boolean
					return outside(point, across) >= room
				end)
				expect(path.splashEye.Y < arena.center.Y).toBe(true)
				for step = 0, 60 do
					local eye = shotAt(path, plan, fall, plan.total * step / 60).cframe.Position
					expect(eye.Y > arena.center.Y + 1 or outside(eye, across) > 1).toBe(true)
				end
			end
		end
	end)

	it("looks down from above the platform at a fall through a hole in it", function()
		local fall = fallOf(Vector3.new(8, 0, 0), Vector3.xAxis, 6, 33)
		local plan = ReplayRules.plan(1, fall.seconds, settings)
		local path = pathOf(fall, WIDE, false, function(point: Vector3, room: number): boolean
			return isClear(point, room) or (point - fall.landing).Magnitude < 6
		end)
		local lowest = math.huge
		for step = 0, 60 do
			lowest = math.min(lowest, shotAt(path, plan, fall, plan.total * step / 60).cframe.Position.Y)
		end
		expect(lowest > arena.center.Y + 2).toBe(true)
		-- (Steep enough to look through a hole that is hardly bigger than the player.)
		local down = path.splashEye - path.stage.landing
		expect(Vector3.new(down.X, 0, down.Z).Magnitude * arena.heightAboveWater / down.Y < 3).toBe(true)
	end)

	it("stays level and straight beside the player with the Screen shake switch off", function()
		local leaning, ahead = 0, 0
		eachFall(function(fall)
			local plan = ReplayRules.plan(1, fall.seconds, settings)
			local path = pathOf(fall, WIDE, true)
			for step = 0, 30 do
				local shot = shotAt(path, plan, fall, plan.total * step / 30)
				leaning = math.max(leaning, math.abs(shot.cframe.RightVector.Y))
			end
			ahead = math.max(ahead, math.abs((path.splashEye - path.stage.landing):Dot(path.way)))
		end)
		expect(leaning < 1e-3).toBe(true)
		expect(ahead < 1e-3).toBe(true)
	end)

	it("stands beside two players who are in the same place", function()
		local fall = fallOf(Vector3.new(29, 0, 0), Vector3.xAxis, 6, 33)
		fall.puncher = fall.victim
		fall.landing = Vector3.new(fall.victim.X, WATER, fall.victim.Z)
		local plan = ReplayRules.plan(1, fall.seconds, settings)
		local eye = shotAt(pathOf(fall, WIDE), plan, fall, 0.2).cframe.Position
		expect(eye == eye and (eye - fall.victim).Magnitude > 6).toBe(true)
	end)
end)

describe("ReplayCamera.horizon", function()
	it("is in the middle for a camera that looks straight at the edge of the sea, and turns with it", function()
		local eye = Vector3.new(0, WATER + 5, 0)
		local edge = Vector3.new(0, WATER, -500)
		local at, turned = ReplayCamera.horizon({ cframe = CFrame.lookAt(eye, edge), fieldOfView = 45 }, WIDE, 500)
		expect(at.X).toBeCloseTo(0.5)
		expect(at.Y).toBeCloseTo(0.5)
		expect(turned).toBeCloseTo(0)
		local leaning = CFrame.lookAt(eye, edge) * CFrame.Angles(0, 0, math.rad(10))
		at, turned = ReplayCamera.horizon({ cframe = leaning, fieldOfView = 45 }, WIDE, 500)
		expect(at.Y).toBeCloseTo(0.5)
		expect(math.abs(turned - 10) < 0.1).toBe(true)
	end)

	it("goes up in the picture when the camera looks down", function()
		local eye = Vector3.new(0, WATER + 5, 0)
		local down = CFrame.lookAt(eye, Vector3.new(0, WATER, -20))
		local at = ReplayCamera.horizon({ cframe = down, fieldOfView = 45 }, WIDE, 500)
		expect(at.Y < 0.4).toBe(true)
	end)
end)
