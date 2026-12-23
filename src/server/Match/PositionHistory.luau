--!strict

-- Remembers where the body parts of every body were over the last moment, so a hit can be checked against where a
-- player was a little while ago (lag forgiveness): what the puncher saw on their screen is slightly behind what the
-- server sees now. A body that was put back by the referee, or moved by the server (onto its start spot, back to the
-- lobby), is forgotten at once, so nobody can be hit where they no longer are.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdaptiveHitboxes = require(ReplicatedStorage.Shared.Game.AdaptiveHitboxes)

local PositionHistory = {}

type Sample = { at: number, snapshot: AdaptiveHitboxes.Snapshot }

export type PositionHistory = {
	-- Notes where the body parts of `body` are at time `at`.
	record: (body: Model, at: number, snapshot: AdaptiveHitboxes.Snapshot) -> (),
	-- Every snapshot noted for `body` from time `since` on, newest first.
	since: (body: Model, since: number) -> { AdaptiveHitboxes.Snapshot },
	-- Forgets everything noted for `body`.
	forget: (body: Model) -> (),
	-- Forgets everything older than `keepSeconds` before `now`, and bodies that are gone.
	prune: (now: number) -> (),
}

-- The most snapshots kept for one body, whatever happens (a server step is about 1/60 of a second).
local MOST_SAMPLES = 32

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
		since = function(body: Model, since: number): { AdaptiveHitboxes.Snapshot }
			local found: { AdaptiveHitboxes.Snapshot } = {}
			local list = samples[body]
			if list ~= nil then
				for index = #list, 1, -1 do
					local sample = list[index]
					if sample.at < since then
						break
					end
					table.insert(found, sample.snapshot)
				end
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
