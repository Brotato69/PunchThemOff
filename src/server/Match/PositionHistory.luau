--!strict

-- Remembers where the body parts of every body were over the last moment, so a hit can be checked against where a
-- player was a little while ago: a hit still counts a moment late (lag forgiveness), and a punch thrown while running or
-- turning is followed again once the server has seen where its player stood (see PunchAim).
--
-- A body the referee puts back is forgotten at once, so nobody can be hit where they never should have been. Moving
-- somewhere else on purpose needs nothing here: a fighter on their start spot cannot be hit for 3 seconds, far longer
-- than anything is remembered, and a player who goes back to the lobby gets a new body.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdaptiveHitboxes = require(ReplicatedStorage.Shared.Game.AdaptiveHitboxes)

local PositionHistory = {}

type Sample = { at: number, snapshot: AdaptiveHitboxes.Snapshot }

export type PositionHistory = {
	-- Notes where the body parts of `body` are at time `at`. One without body parts is a body nobody can hit then.
	record: (body: Model, at: number, snapshot: AdaptiveHitboxes.Snapshot) -> (),
	-- Where `body` was from time `from` to `to`, newest first. If nothing was noted in that time (the server was busy for
	-- a moment, or the body was just put back), the nearest note counts: the last one before it, or else the first after.
	during: (body: Model, from: number, to: number) -> { AdaptiveHitboxes.Snapshot },
	-- Forgets everything noted for `body`.
	forget: (body: Model) -> (),
	-- Forgets everything older than `keepSeconds` before `now`, and bodies that are gone.
	prune: (now: number) -> (),
}

-- The most snapshots kept for one body, whatever happens (a server step is about 1/60 of a second).
local MOST_SAMPLES = 48

function PositionHistory.new(keepSeconds: number): PositionHistory
	-- Weak keys, so a removed body is forgotten by itself.
	local samples: { [Model]: { Sample } } = setmetatable({}, { __mode = "k" }) :: any

	return {
		record = function(body: Model, at: number, snapshot: AdaptiveHitboxes.Snapshot)
			local list = samples[body]
			if list == nil then
				list = {}
				samples[body] = list
			end
			table.insert(list, { at = at, snapshot = snapshot })
			if #list > MOST_SAMPLES then
				table.remove(list, 1)
			end
		end,
		during = function(body: Model, from: number, to: number): { AdaptiveHitboxes.Snapshot }
			local found: { AdaptiveHitboxes.Snapshot } = {}
			local list = samples[body]
			if list == nil then
				return found
			end
			for index = #list, 1, -1 do
				local sample = list[index]
				if sample.at < from then
					if #found == 0 then
						table.insert(found, sample.snapshot)
					end
					break
				elseif sample.at <= to then
					table.insert(found, sample.snapshot)
				end
			end
			if #found == 0 and #list > 0 then
				table.insert(found, list[1].snapshot)
			end
			return found
		end,
		forget = function(body: Model)
			samples[body] = nil
		end,
		prune = function(now: number)
			local oldest = now - keepSeconds
			for body, list in samples do
				local keep = 1
				while keep <= #list and list[keep].at < oldest do
					keep += 1
				end
				if keep > 1 then
					table.move(list, keep, #list, 1)
					for index = #list - keep + 2, #list do
						list[index] = nil
					end
				end
				if #list == 0 or body.Parent == nil then
					samples[body] = nil
				end
			end
		end,
	}
end

return PositionHistory
