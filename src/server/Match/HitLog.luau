--!strict

-- Remembers who last hit each fighter, and when, so a knock-off can be credited to them (the rule is in Credit).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Credit = require(ReplicatedStorage.Shared.Game.Credit)

export type HitLog = {
	-- `by` hit `victim` at `at` (os.clock()), or their gloves clashed.
	record: (victim: number, by: number, at: number, isClash: boolean?) -> (),
	-- Who gets the credit when `victim` goes out at `at`, if anyone.
	creditFor: (victim: number, at: number) -> number?,
	-- The same, but only for a punch at most `maxAge` seconds before, and not when the last thing was a clash (for the
	-- knockout replay).
	recentPunchFor: (victim: number, at: number, maxAge: number) -> number?,
	-- Forgets every hit (a new match starts).
	clear: () -> (),
}

local HitLog = {}

function HitLog.new(creditSeconds: number): HitLog
	local lastHits: { [number]: Credit.Hit } = {}
	-- The last hit again, but only if it was a punch.
	local lastPunches: { [number]: Credit.Hit? } = {}
	return {
		record = function(victim: number, by: number, at: number, isClash: boolean?)
			local hit = { by = by, at = at }
			lastHits[victim] = hit
			lastPunches[victim] = if isClash then nil else hit
		end,
		creditFor = function(victim: number, at: number): number?
			return Credit.forFall(lastHits[victim], victim, at, creditSeconds)
		end,
		recentPunchFor = function(victim: number, at: number, maxAge: number): number?
			local punch = lastPunches[victim]
			if punch == nil or at < punch.at then
				return nil
			end
			return Credit.forFall(punch, victim, at, math.min(creditSeconds, maxAge))
		end,
		clear = function()
			table.clear(lastHits)
			table.clear(lastPunches)
		end,
	}
end

return HitLog
