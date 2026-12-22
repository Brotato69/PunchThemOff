--!strict

-- Counts each player's punches in one match for the analytics, every punch once: it hit someone (however many it hit
-- on its way out), it ended in a glove clash before it hit anyone, or it missed (neither). Every clash is counted as
-- well, also one that came after the glove had already hit someone on its way out.
local PunchTally = {}

export type Totals = {
	thrown: number,
	missed: number,
	clashes: number,
}

export type PunchTally = {
	-- A punch of this player started.
	thrown: (userId: number) -> (),
	-- Their punch that is out hit someone.
	landed: (userId: number) -> (),
	-- Their punch that is out ended in a glove clash.
	clashed: (userId: number) -> (),
	totals: (userId: number) -> Totals,
	-- Starts again from nothing, for a new match.
	clear: () -> (),
}

function PunchTally.new(): PunchTally
	local thrown: { [number]: number } = {}
	-- The punches that hit someone or clashed, each counted once.
	local counted: { [number]: number } = {}
	local clashes: { [number]: number } = {}
	-- The players whose latest punch has neither hit nor clashed yet.
	local open: { [number]: boolean } = {}

	-- The latest punch hit or clashed: it is no miss.
	local function settle(userId: number)
		if open[userId] then
			open[userId] = nil
			counted[userId] = (counted[userId] or 0) + 1
		end
	end

	return {
		thrown = function(userId: number)
			thrown[userId] = (thrown[userId] or 0) + 1
			open[userId] = true
		end,
		landed = settle,
		clashed = function(userId: number)
			clashes[userId] = (clashes[userId] or 0) + 1
			settle(userId)
		end,
		totals = function(userId: number): Totals
			local count = thrown[userId] or 0
			return {
				thrown = count,
				missed = count - (counted[userId] or 0),
				clashes = clashes[userId] or 0,
			}
		end,
		clear = function()
			table.clear(thrown)
			table.clear(counted)
			table.clear(clashes)
			table.clear(open)
		end,
	}
end

return PunchTally
