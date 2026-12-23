--!strict

-- A player's own punch, as their own screen keeps track of it: how long it keeps them in place, when they can punch
-- again, and which messages from the server are about it. The screen shows a punch the moment the button is pressed; what
-- comes of it is up to the server, whose answer comes a moment later.
--
-- Every punch gets a number, which goes to the server with the press and comes back with the answer. So word of an
-- earlier punch (on a slow connection), or of one thrown with the body the player had before, never touches the punch
-- that is out now.
--
-- Plain bookkeeping on the time it is given, so every rule can be tested. PunchClient feeds it from the real game.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local PunchRules = require(ReplicatedStorage.Shared.Game.PunchRules)

export type OwnPunch = {
	-- Punch was pressed. Returns the number of the punch that starts, or nil while the last one is not over.
	press: (now: number) -> number?,
	-- The server says this punch hit somebody, so it is no miss: the player is free as soon as the glove is back.
	landed: (press: number) -> (),
	-- The server says this punch ended in a clash: the player stays in place until the glove has sprung back and they
	-- have landed from the hop, whichever is later. Returns whether it is the punch that is out now.
	clashed: (press: number, now: number) -> boolean,
	-- The server did not let this punch through, or stopped it: the player can walk again at once, and punch again when
	-- the glove has sprung back. Returns whether it is the punch that is out now.
	stopped: (press: number, now: number) -> boolean,
	-- Whether the punch keeps the player in place right now.
	isLocked: (now: number) -> boolean,
	-- The player got a new body: their last punch is over, and no word of it counts any more.
	reset: () -> (),
}

local OwnPunch = {}

function OwnPunch.new(glove: Config.GloveSettings): OwnPunch
	-- The number of the last punch (or of the body the player has now, after a reset), and when it started.
	local current = 0
	local startedAt = 0
	-- Whether that punch ended in a clash (a hit it made before that does not end the clash's lock sooner).
	local inClash = false
	-- Until when it keeps the player in place, and until when they cannot punch again.
	local lockedUntil = 0
	local busyUntil = 0

	return {
		press = function(now: number): number?
			if now < busyUntil then
				return nil
			end
			current += 1
			startedAt = now
			inClash = false
			-- A miss, until the server says otherwise.
			lockedUntil = now + PunchRules.lockTime(true, glove)
			busyUntil = lockedUntil
			return current
		end,
		landed = function(press: number)
			if press ~= current or inClash then
				return
			end
			lockedUntil = math.min(lockedUntil, startedAt + PunchRules.lockTime(false, glove))
			busyUntil = math.min(busyUntil, startedAt + PunchRules.lockTime(false, glove))
		end,
		clashed = function(press: number, now: number): boolean
			if press ~= current then
				return false
			end
			inClash = true
			lockedUntil = startedAt + PunchRules.clashLockTime(now - startedAt, glove)
			busyUntil = lockedUntil
			return true
		end,
		stopped = function(press: number, now: number): boolean
			if press ~= current then
				return false
			end
			lockedUntil = math.min(lockedUntil, now)
			busyUntil = math.min(busyUntil, now + glove.retractTime)
			return true
		end,
		isLocked = function(now: number): boolean
			return now < lockedUntil
		end,
		reset = function()
			current += 1
			lockedUntil = 0
			busyUntil = 0
		end,
	}
end

return OwnPunch
