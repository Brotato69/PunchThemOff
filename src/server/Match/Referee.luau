--!strict

-- Decides when the server puts a fighter right, from where it sees their character (adapted from Bombastic's
-- referee). A player's own computer moves their character, so a cheater could walk while their glove is out, run
-- faster than anyone, jump across the platform or hang in the air over the water. The server cannot stop their
-- computer, but it sees where the character ends up, and this says what to do about it:
--
-- 1. Moving while punching: back to where they came to a stop for the punch (the glove locks a player in place). The
--    server sees a body a moment later than its player's button, so for the first moment after a press the body may
--    still come to where it was pressed; only rule 2 holds then.
-- 2. A jump nobody can walk (a teleport), or covering ground faster than walking allows: back to where they were.
-- 3. Hanging in the air with nothing to stand on: the server takes over the character, so it drops.
--
-- Nobody is removed from a match: the cheat simply stops working. Every limit is generous, so lag never gets an honest
-- player put back, and if a very bad connection ever does, they only stand where they were a moment before.
--
-- Plain numbers and positions only (nothing from the world), so every rule can be tested. RefereeService feeds it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

-- What the server sees of one fighter.
export type Observation = {
	-- Where the middle of their body (the HumanoidRootPart) is.
	position: Vector3,
	-- Whether their feet are on, or just above, something solid.
	grounded: boolean,
	-- How fast they drop, in studs per second (below 0 while going up).
	fallSpeed: number,
	-- Whether the server controls their movement for a reason of its own (limp from a punch, locked for the 3-2-1).
	-- Their computer cannot move them then, so where they go is never held against them. The referee's own hold does
	-- not count here.
	serverControlled: boolean,
	-- Until when their glove keeps them in place (os.clock()), if a punch is out. Nil: not punching.
	punchLockedUntil: number?,
}

export type Reason = "MovedWhilePunching" | "Teleported" | "TooFast" | "Hanging" | "Standing" | "HeldLongEnough"

-- What to do about one fighter.
export type Verdict = {
	userId: number,
	-- "PutBack": move them to `position`. "Hold": the server takes over their movement. "Release": it gives it back.
	action: "PutBack" | "Hold" | "Release",
	position: Vector3?,
	reason: Reason,
	-- A short description with the numbers, for the Output window.
	details: string,
}

export type Referee = {
	-- A punch by this fighter started, with the middle of their body at `position`.
	punched: (userId: number, now: number, position: Vector3) -> (),
	-- Looks at every fighter being judged, and says what to do. A fighter missing from `observations` is no longer
	-- judged and is forgotten (and given back, if the referee was holding them).
	check: (now: number, observations: { [number]: Observation }) -> { Verdict },
	-- Whether this fighter, seen at `position`, may start a punch now: not just after being put back, not while held in
	-- the air, and not right after a jump nobody can walk (the next check puts them back for it).
	mayPunch: (userId: number, now: number, position: Vector3) -> boolean,
	-- Whether the referee holds this fighter (they hung in the air).
	isHolding: (userId: number) -> boolean,
}

type Sighting = { at: number, position: Vector3 }

type Track = {
	-- Where they were over the last few seconds of free movement, oldest first.
	trail: { Sighting },
	-- Their current punch: when it started, where they came to a stop for it (the latest place while they still may),
	-- and whether they were on their way up there (they jumped before they pressed).
	punchAt: number?,
	punchFrom: Vector3?,
	punchRising: boolean,
	-- Seconds in the air (not falling) since they last stood.
	airSeconds: number,
	-- When the referee took over their movement, while it holds them.
	heldSince: number?,
	-- After being put back, their screen needs a moment to hear about it: until then they are not judged.
	settleUntil: number,
	-- No punching until then (just put back).
	blockedUntil: number,
}

-- The longest gap between two looks that counts as time in the air, so a server hiccup is not held against anyone.
local LONGEST_STEP_SECONDS = 0.5
-- How long a player's screen gets to hear that they were put back (a slow connection takes this long), in seconds.
local SETTLE_SECONDS = 0.5
-- A body that went up this far (studs) since the last look, or goes up this fast (studs per second), is jumping.
local RISING_STUDS = 0.5
local RISING_SPEED = 5

local Referee = {}

-- How far apart two places are along the ground, ignoring height.
function Referee.flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function studs(value: number): string
	return string.format("%.1f", value)
end

-- Where someone was seen in the last moment, if nobody can have walked from there to `position` since: a teleport. Also
-- returns how far that is, in studs. (The server sees a teleport smoothed out over a few frames, so every place they
-- were at in the last moment counts, not only the last look.) Nil if they can have walked.
local function leapTo(
	trail: { Sighting },
	now: number,
	position: Vector3,
	settings: Config.RefereeSettings
): (Sighting?, number)
	local from: Sighting? = nil
	local leap = 0
	for index = #trail, 1, -1 do
		local sighting = trail[index]
		if sighting.at < now - settings.teleportSeconds then
			break
		end
		local distance = Referee.flatDistance(sighting.position, position)
		if distance > leap then
			from, leap = sighting, distance
		end
	end
	if leap > settings.teleportStuds then
		return from, leap
	end
	return nil, leap
end

-- `walkSpeed`: how fast a fighter walks, in studs per second (the speed limit is a multiple of it).
function Referee.new(settings: Config.RefereeSettings, walkSpeed: number): Referee
	local tracks: { [number]: Track } = {}
	local lastCheckAt: number? = nil

	local function trackOf(userId: number): Track
		local track = tracks[userId]
		if track == nil then
			track = {
				trail = {},
				punchAt = nil,
				punchFrom = nil,
				punchRising = false,
				airSeconds = 0,
				heldSince = nil,
				settleUntil = 0,
				blockedUntil = 0,
			}
			tracks[userId] = track
		end
		return track
	end

	local function forgetPunch(track: Track)
		track.punchAt = nil
		track.punchFrom = nil
		track.punchRising = false
	end

	-- After being put back to `position`, they are watched from there again once their screen has heard about it. If
	-- their computer ignores it, the next look sees them far from it: a jump, and they go back again. Their punch is
	-- forgotten, and they cannot throw a new one for a moment.
	local function startOver(track: Track, now: number, position: Vector3)
		track.settleUntil = now + SETTLE_SECONDS
		track.blockedUntil = now + settings.punchBlockSeconds
		-- (Where they should be from the moment their screen has heard about it.)
		track.trail = { { at = track.settleUntil, position = position } }
		track.airSeconds = 0
		forgetPunch(track)
	end

	local self = {} :: Referee

	function self.punched(userId: number, now: number, position: Vector3)
		local track = trackOf(userId)
		track.punchAt = now
		track.punchFrom = position
		track.punchRising = false
	end

	function self.mayPunch(userId: number, now: number, position: Vector3): boolean
		local track: Track? = tracks[userId]
		if track == nil then
			return true
		end
		return track.heldSince == nil
			and now >= track.blockedUntil
			and leapTo(track.trail, now, position, settings) == nil
	end

	function self.isHolding(userId: number): boolean
		local track = tracks[userId]
		return track ~= nil and track.heldSince ~= nil
	end

	function self.check(now: number, observations: { [number]: Observation }): { Verdict }
		local verdicts: { Verdict } = {}
		local step = if lastCheckAt ~= nil then math.clamp(now - lastCheckAt, 0, LONGEST_STEP_SECONDS) else 0
		lastCheckAt = now

		-- Anyone no longer judged is forgotten, and given back if the referee holds them.
		for userId, track in tracks do
			if observations[userId] == nil then
				if track.heldSince ~= nil then
					table.insert(verdicts, {
						userId = userId,
						action = "Release",
						reason = "HeldLongEnough",
						details = "no longer in the fight",
					})
				end
				tracks[userId] = nil
			end
		end

		for userId, seen in observations do
			local track = trackOf(userId)
			local position = seen.position

			-- Held in the air by the referee: given back once they stand, or after a while at most (whatever holds them
			-- up then is real, since the server itself moves them).
			local heldSince = track.heldSince
			if heldSince ~= nil then
				local standing = seen.grounded
				if standing or now - heldSince >= settings.holdMaxSeconds then
					track.heldSince = nil
					track.trail = { { at = now, position = position } }
					track.airSeconds = 0
					table.insert(verdicts, {
						userId = userId,
						action = "Release",
						position = position,
						reason = if standing then "Standing" else "HeldLongEnough",
						details = if standing then "standing again" else "held long enough",
					})
				end
				continue
			end

			-- The server moves them itself (limp, or locked for the 3-2-1): nothing is judged, and they start afresh.
			if seen.serverControlled then
				track.trail = {}
				track.airSeconds = 0
				forgetPunch(track)
				continue
			end

			-- Just put back: their screen is still hearing about it.
			if now < track.settleUntil then
				continue
			end

			-- 1. The glove locks a player in place while it is out. They pressed a moment before the server sees them
			-- there, so first their body comes to a stop, and from then on it stays put until just before the end.
			local punchAt, punchFrom, lockedUntil = track.punchAt, track.punchFrom, seen.punchLockedUntil
			if punchAt == nil or punchFrom == nil or lockedUntil == nil or now > lockedUntil then
				forgetPunch(track)
			elseif now - punchAt <= settings.punchSettleSeconds then
				track.punchRising = position.Y - punchFrom.Y > RISING_STUDS or seen.fallSpeed < -RISING_SPEED
				track.punchFrom = position
			elseif now <= lockedUntil - settings.punchEdgeSeconds then
				local drift = Referee.flatDistance(punchFrom, position)
				local rise = position.Y - punchFrom.Y
				local jumped = rise > settings.punchRiseStuds and not track.punchRising
				if drift > settings.punchMoveStuds or jumped then
					startOver(track, now, punchFrom)
					table.insert(verdicts, {
						userId = userId,
						action = "PutBack",
						position = punchFrom,
						reason = "MovedWhilePunching",
						details = `moved {studs(drift)} studs and rose {studs(rise)} while punching`,
					})
					continue
				end
			end

			-- 2. A jump nobody can walk in a moment: a teleport.
			local trail = track.trail
			local from, jump = leapTo(trail, now, position, settings)
			if from ~= nil then
				startOver(track, now, from.position)
				table.insert(verdicts, {
					userId = userId,
					action = "PutBack",
					position = from.position,
					reason = "Teleported",
					details = `jumped {studs(jump)} studs in {studs(now - from.at)} seconds`,
				})
				continue
			end

			-- 3. Covering more ground than walking allows, over the last few seconds (so a lag spike evens out). The whole
			-- way counts, not just where they ended up.
			table.insert(trail, { at = now, position = position })
			while #trail > 1 and trail[2].at <= now - settings.speedWindowSeconds do
				table.remove(trail, 1)
			end
			local first = trail[1]
			local seconds = now - first.at
			if seconds >= settings.speedWindowSeconds / 2 then
				local walked = 0
				for index = 2, #trail do
					walked += Referee.flatDistance(trail[index - 1].position, trail[index].position)
				end
				local speed = walked / seconds
				if speed > walkSpeed * settings.speedFactor then
					startOver(track, now, first.position)
					table.insert(verdicts, {
						userId = userId,
						action = "PutBack",
						position = first.position,
						reason = "TooFast",
						details = `moved {studs(speed)} studs a second, but walking is {walkSpeed}`,
					})
					continue
				end
			end

			-- 4. In the air with nothing to stand on, and not falling: the server takes over, so they drop.
			if seen.grounded or seen.fallSpeed >= settings.fallingSpeed then
				track.airSeconds = 0
			else
				track.airSeconds += step
				if track.airSeconds >= settings.holdAirSeconds then
					track.heldSince = now
					track.airSeconds = 0
					table.insert(verdicts, {
						userId = userId,
						action = "Hold",
						position = position,
						reason = "Hanging",
						details = `in the air for {studs(settings.holdAirSeconds)} seconds without falling`,
					})
				end
			end
		end

		return verdicts
	end

	return self
end

return Referee
