--!strict

-- Plays one knockout replay on this player's own screen: the stripes sweep the film on, the punch lands in slow motion,
-- the player flies off and splashes into the water, and a wave takes them back to the lobby. It shows copies of the two
-- players and the platform, moved as they were recorded (ReplayFilm), in a picture of its own (ReplayScreen). The match
-- goes on underneath: nothing of the game itself is moved, slowed down or changed.
--
-- `Skip` goes straight to the wave, and `Watch match` lets the stripes sweep the film off again. The film never takes
-- longer than planned (ReplayRules), and runs a little faster when everyone goes back to the lobby before it would be
-- over.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(ReplicatedStorage.Shared.Game.Cosmetics)
local ImpactRules = require(ReplicatedStorage.Shared.Game.ImpactRules)
local PunchRules = require(ReplicatedStorage.Shared.Game.PunchRules)
local ReplayCamera = require(ReplicatedStorage.Shared.Game.ReplayCamera)
local ReplayFilm = require(ReplicatedStorage.Shared.Game.ReplayFilm)
local ReplayPose = require(ReplicatedStorage.Shared.Game.ReplayPose)
local ReplayRules = require(ReplicatedStorage.Shared.Game.ReplayRules)
local Safely = require(ReplicatedStorage.Shared.Safely)
local SoundSpots = require(ReplicatedStorage.Shared.Game.SoundSpots)
local Trove = require(ReplicatedStorage.Packages.Trove)
local Sfx = require(script.Parent.Parent.Audio.Sfx)
local GloveRig = require(script.Parent.Parent.Punch.GloveRig)
local ReplayScene = require(script.Parent.ReplayScene)
local ReplayScreen = require(script.Parent.ReplayScreen)
local ReplayVisuals = require(script.Parent.ReplayVisuals)

local ReplayView = {}

-- The copies of the two players and the platform that play in the film.
export type Cast = {
	victim: ReplayVisuals.Copy,
	puncher: ReplayVisuals.Copy,
	platform: { BasePart },
}

-- What to show: the film, and whether the picture keeps still (the Screen shake switch is off).
export type Clip = { film: ReplayFilm.Film, calm: boolean }

export type Options = {
	-- The line at the top: who did it, and how the match ended once it is over.
	message: () -> string,
	-- How long it takes until everyone goes back to the lobby anyway, in seconds, and whether there is a fight to watch.
	secondsLeft: () -> number,
	canWatch: () -> boolean,
	-- The film is over or was skipped: the wave comes up, and the player can go back to the lobby now.
	goBack: () -> (),
	-- The player wants to watch the match. The film is off the screen, and the stripes are about to open.
	watch: () -> (),
	-- Everything is gone from the screen (also after an error or `stop`).
	closed: () -> (),
}

export type ReplayView = {
	-- The player stands in the lobby: the wave can go down.
	arrived: () -> (),
	-- Takes everything off the screen at once.
	stop: () -> (),
}

-- How many parts of the platform are copied in one frame.
local PIECES_AT_ONCE = 40
-- The star behind the hit: how much bigger than in the match, and how long it pops in, stays and goes.
local STAR = 1.5
local STAR_IN, STAR_HOLD, STAR_OUT = 0.07, 0.5, 0.2
-- How long the streaks take to appear, and to be gone before the splash.
local STREAKS_IN, STREAKS_OUT = 0.2, 0.15
-- What is still heard of the match during the film.
local WORLD_SHARE = 0.25

-- Copies what plays in the film, a bit every frame, so the match does not stutter. Nil when it cannot be copied, or when
-- `isNeeded` says no in between. (The body of a player who went out is taken away after a second: call it at once.)
function ReplayView.cast(hit: ReplayFilm.Hit, isNeeded: () -> boolean): Cast?
	local copies: { ReplayVisuals.Copy } = {}
	local platform: { BasePart } = {}
	for _, track in { hit.victim, hit.puncher } do
		local copy = if track.body.Parent ~= nil then ReplayVisuals.body(track.body, track.parts, track.solid) else nil
		if copy == nil or #copy.moving == 0 then
			return nil
		end
		table.insert(copies, copy)
		task.wait()
		if not isNeeded() then
			return nil
		end
	end
	for index, piece in hit.platform do
		table.insert(platform, ReplayVisuals.piece(piece.part, piece.cframe, piece.color, piece.transparency))
		if index % PIECES_AT_ONCE == 0 then
			task.wait()
			if not isNeeded() then
				return nil
			end
		end
	end
	return { victim = copies[1], puncher = copies[2], platform = platform }
end

-- Puts one player and their glove in the film. The function it returns shows them as they are at a moment (see
-- ReplayRules). `extensionAt`: how far out their glove is then, and `swingAt`: how their body swings (nil: as recorded).
local function newActor(
	world: WorldModel,
	role: ReplayFilm.Role,
	copy: ReplayVisuals.Copy,
	extensionAt: ((moment: number) -> number)?,
	swingAt: ((moment: number) -> ReplayPose.Swing?)?
): (moment: number) -> ()
	copy.model.Parent = world
	local track = role.track
	local root, chest = track.root, track.root
	local names: { string } = {}
	for index, part in track.parts do
		names[index] = part.Name
		if part.Name == "UpperTorso" or part.Name == "Torso" then
			chest = index
		end
	end
	local bends = ReplayPose.bends(names, track.links)
	local rig: GloveRig.GloveRig? = nil
	for _, look in role.looks do
		local drawn = track.looks[look].glove
		if rig == nil and drawn ~= nil then
			rig = GloveRig.new(world, Catalogue.gloveLook(drawn.gloveId), Catalogue.springLook(drawn.springId))
		end
	end

	local function bodyAt(moment: number): { CFrame }
		local from, to, share = ReplayRules.around(role.moments, moment)
		local before, after = track.looks[role.looks[from]].places, track.looks[role.looks[to]].places
		local places: { CFrame } = table.create(#before)
		for index, place in before do
			places[index] = place:Lerp(after[index], share)
		end
		local swing = if swingAt ~= nil then swingAt(moment) else nil
		return ReplayPose.place(places, track.links, root, ReplayFilm.middleAt(role, moment), swing, bends)
	end

	-- Where the glove is held, and how far out it is. In a match, a player who is down shows no glove. In the film it
	-- springs back to their chest while they fly, and stays there as it was when it was last seen.
	local function gloveAt(moment: number, body: { CFrame }): (CFrame?, number)
		local held, extension = ReplayFilm.gloveAt(role, moment)
		if held ~= nil then
			return held, if extensionAt ~= nil then extensionAt(moment) else extension
		end
		for index = ReplayRules.around(role.moments, moment), 1, -1 do
			local look = track.looks[role.looks[index]]
			local seen = look.glove
			if seen ~= nil then
				local since = moment - role.moments[index]
				return body[chest] * look.places[chest]:ToObjectSpace(ReplayFilm.held(seen)),
					PunchRules.springBack(seen.extension, since, Config.glove)
			end
		end
		return nil, 0
	end

	return function(moment: number)
		local body = bodyAt(moment)
		ReplayVisuals.pose(copy, body)
		if rig ~= nil then
			local held, extension = gloveAt(moment, body)
			rig.setVisible(held ~= nil)
			if held ~= nil then
				rig.place(held * CFrame.new(0, 0, -extension), extension)
			end
		end
	end
end

-- How big the star is `since` seconds after the hit, as a share of its full size.
local function starShare(since: number): number
	if since < 0 then
		return 0
	elseif since < STAR_IN then
		return since / STAR_IN
	end
	return math.clamp(1 - (since - STAR_IN - STAR_HOLD) / STAR_OUT, 0, 1)
end

function ReplayView.play(clip: Clip, cast: Cast, options: Options): ReplayView
	local settings = Config.knockoutReplay
	local film = clip.film
	local hit, plan = film.hit, film.plan
	local me = Players.LocalPlayer
	local trove = Trove.new()
	local open = true
	local function close()
		if open then
			open = false
			trove:Destroy()
			options.closed()
		end
	end

	-- How far the film is, whether the player is leaving it, and how. The wave rises from 0 to 1.
	local elapsed = 0
	local leaving = false
	local sentBack = false
	local level = 0
	local coveredAt: number? = nil
	local hasArrived = false
	local sweep: number? = nil
	local function mayPress(): boolean
		return elapsed >= settings.guardSeconds and not leaving and sweep == nil
	end

	local puncher = Players:GetPlayerByUserId(hit.by)
	local comic = Catalogue.comicLook(Cosmetics.wornBy(puncher, "ComicText"))
	local screen, removeScreen = ReplayScreen.mount(me:WaitForChild("PlayerGui"), {
		word = if comic ~= nil then Cosmetics.comicWord(comic, hit.damage) else nil,
		comic = comic,
		onSkip = function()
			if mayPress() then
				leaving = true
			end
		end,
		onWatch = function()
			if mayPress() and options.canWatch() then
				sweep = 0
			end
		end,
	})
	trove:Add(removeScreen)

	-- (Which way they fly is only known once both are there.)
	local way = Vector3.zAxis
	local function swingAt(moment: number): ReplayPose.Swing?
		if moment <= 0 then
			return nil
		end
		local flown = math.clamp(moment / plan.flight, 0, 1)
		local late = 1 - math.clamp(moment / settings.trailSeconds, 0, 1)
		return {
			way = way,
			lean = math.rad(settings.leanDegrees) * flown * flown * (3 - 2 * flown),
			trail = settings.trail * (1 - late ^ 3),
		}
	end
	local poseVictim = newActor(screen.world, film.victim, cast.victim, nil, swingAt)
	local posePuncher = newActor(screen.world, film.puncher, cast.puncher, film.extensionAt)
	for _, part in cast.platform do
		part.Parent = screen.world
	end
	local victimAt, puncherAt = ReplayFilm.middleAt(film.victim, 0), ReplayFilm.middleAt(film.puncher, 0)
	local splashAt = ReplayFilm.middleAt(film.victim, plan.flight)
	local landing = Vector3.new(splashAt.X, Config.arena.center.Y - Config.arena.heightAboveWater, splashAt.Z)
	local size = ImpactRules.drawScale(ImpactRules.size(hit.damage, Config.impact))
	local victimLow, victimHigh = ReplayFilm.reachAt(film.victim, 0)
	local puncherLow, puncherHigh = ReplayFilm.reachAt(film.puncher, 0)

	-- What is left of the platform, seen from above.
	local solid = OverlapParams.new()
	solid.FilterType = Enum.RaycastFilterType.Include
	solid.FilterDescendantsInstances = table.clone(cast.platform) :: any
	local thick = Config.arena.tileThickness
	local function isClear(point: Vector3, room: number): boolean
		local at = CFrame.new(point.X, Config.arena.center.Y - thick / 2, point.Z)
		return #screen.world:GetPartBoundsInBox(at, Vector3.new(room * 2, thick / 2, room * 2), solid) == 0
	end
	-- (The way of the camera is only worked out again when the screen changes.)
	local filmed: ReplayCamera.Path? = nil
	local filmedFor = Vector2.zero
	local function pathNow(): ReplayCamera.Path
		local pixels = screen.size()
		local known = filmed
		if known ~= nil and pixels == filmedFor then
			return known
		end
		local path = ReplayCamera.path({
			victim = victimAt,
			puncher = puncherAt,
			landing = landing,
			highest = math.max(victimHigh, puncherHigh),
			lowest = math.min(victimLow, puncherLow),
			aspect = pixels.X / math.max(pixels.Y, 1),
			share = screen.share(),
			calm = clip.calm,
			isClear = isClear,
		}, settings)
		filmed, filmedFor = path, pixels
		return path
	end
	local first = pathNow()
	way = first.way
	local scene = ReplayScene.new(
		screen.world,
		victimAt:Lerp(landing, 0.5),
		ReplayCamera.at(first, plan, plan.hitAt, victimAt, settings).cframe.LookVector,
		Catalogue.hitLook(Cosmetics.wornBy(puncher, "HitEffect")),
		Catalogue.splashLook(Cosmetics.wornBy(me, "Splash"))
	)
	screen.viewport.LightDirection = -(first.side * 0.5 + first.way * 0.35 + Vector3.yAxis)

	-- Draws the film as it is `at` seconds after its start.
	local function draw(at: number)
		local moment = ReplayRules.momentAt(plan, at, settings)
		poseVictim(moment)
		posePuncher(moment)
		local follow = ReplayFilm.middleAt(film.victim, moment)

		local path = pathNow()
		local aspect = path.stage.aspect
		local shot = ReplayCamera.at(path, plan, at, follow, settings)
		screen.camera.CFrame = shot.cframe
		screen.camera.FieldOfView = shot.fieldOfView
		screen.horizon(ReplayCamera.horizon(shot, aspect, Config.arena.waterRadius))
		screen.progress(at / plan.total)

		scene.shadow(1, follow)
		scene.shadow(2, ReplayFilm.middleAt(film.puncher, moment))
		local since = at - plan.hitAt
		scene.star(film.point, Config.effects.burstStuds * size * STAR * starShare(since), shot.cframe)
		local place, depth = ReplayCamera.project(shot, aspect, film.point)
		local stud = ReplayCamera.studShare(shot, depth) * screen.size().Y
		screen.impact(if depth > 0 then since else -1, place, stud, size, clip.calm)
		local flown = math.min((at - plan.fliesAt) / STREAKS_IN, (plan.landsAt - at) / STREAKS_OUT, 1)
		local step = 0.02
		local before = ReplayFilm.middleAt(film.victim, moment - step)
		local after = ReplayFilm.middleAt(film.victim, moment + step)
		scene.streaks(follow, (after - before) / (2 * step), if clip.calm then 0 else flown)
		scene.splash(landing, at - plan.landsAt)
	end

	-- The sounds of the film, in order: when each one plays, how loud and how fast.
	local slow = settings.soundSpeed
	local cues: { { at: number, name: SoundSpots.SpotName, loudness: number, speed: number } } = {
		{ at = 0, name = "Whoosh", loudness = 0.7, speed = 1.3 },
		{ at = math.max(plan.hitAt - 0.3, plan.opensAt), name = "Whoosh", loudness = 0.9, speed = slow },
		{ at = plan.hitAt, name = "Hit", loudness = 1.2, speed = slow },
		{ at = plan.fliesAt + 0.05, name = "Whoosh", loudness = 1, speed = slow * 0.7 },
		{ at = plan.landsAt, name = "Splash", loudness = 1.1, speed = slow },
	}
	local played = 0
	Sfx.turnDownWorld(WORLD_SHARE)
	trove:Add(function()
		Sfx.turnDownWorld(1)
	end)

	local filming = true
	local function endFilm()
		filming = false
		screen.show(false)
	end

	local function step(seconds: number)
		if filming then
			elapsed += seconds * ReplayRules.hurry(plan, elapsed, options.secondsLeft())
			while played < #cues and elapsed >= cues[played + 1].at do
				played += 1
				local cue = cues[played]
				trove:Add(Sfx.play(cue.name, cue.loudness, cue.speed))
			end
			screen.show(elapsed >= plan.opensAt)
			screen.say(options.message())
			screen.canWatch(options.canWatch())
			draw(math.min(elapsed, plan.total))
		end

		local sweeping = sweep
		if sweeping ~= nil then
			-- The stripes sweep the film off, and then the match shows.
			local now = sweeping + seconds / settings.wipeSeconds
			sweep = now
			screen.stripes(now)
			if now >= 0.5 and filming then
				endFilm()
				options.watch()
			elseif now >= 1 then
				close()
			end
			return
		end
		screen.stripes(elapsed / settings.wipeSeconds)

		-- The wave comes up over the end of the film, and goes down again once the player is in the lobby.
		local covered = coveredAt
		if covered == nil then
			if not sentBack and (leaving or elapsed >= plan.total - settings.waveSeconds) then
				-- (The way to the lobby takes a moment too, so the player is there when the wave goes down.)
				leaving, sentBack = true, true
				options.goBack()
			end
			if leaving then
				level = math.min(level + seconds / settings.waveSeconds, 1)
			end
			if level >= 1 then
				coveredAt = os.clock()
				endFilm()
			end
		elseif hasArrived or os.clock() - covered >= settings.lobbyWait then
			level = math.max(level - seconds / settings.waveSeconds, 0)
			if level == 0 then
				close()
				return
			end
		end
		screen.wave(level)
	end

	trove:Connect(RunService.RenderStepped, function(seconds: number)
		if open and not Safely.run("KnockoutReplay", function()
			step(seconds)
		end) then
			close()
		end
	end)

	return {
		arrived = function()
			hasArrived = true
		end,
		stop = close,
	}
end

return ReplayView
