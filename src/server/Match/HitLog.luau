--!strict

-- Remembers who last hit each fighter, and when, so a knock-off can be credited to them (the rule is in Credit).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Credit = require(ReplicatedStorage.Shared.Game.Credit)

export type HitLog = {
	-- `by` hit `victim` at `at` (os.clock()).
	record: (victim: number, by: number, at: number) -> (),
	-- Who gets the credit when `victim` goes out at `at`, if anyone.
	creditFor: (victim: number, at: number) -> number?,
	-- Forgets every hit (a new match starts).
	clear: () -> (),
}

local HitLog = {}

function HitLog.new(creditSeconds: number): HitLog
	local lastHits: { [number]: Credit.Hit } = {}
	return {
		record = function(victim: number, by: number, at: number)
			lastHits[victim] = { by = by, at = at }
		end,
		creditFor = function(victim: number, at: number): number?
			return Credit.forFall(lastHits[victim], victim, at, creditSeconds)
		end,
		clear = function()
			table.clear(lastHits)
		end,
	}
end

return HitLog
