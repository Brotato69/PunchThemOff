--!strict

-- Remembers where bodies were over the last moment, so a hit can be checked against where a player was a little while
-- ago (lag forgiveness): what the puncher saw on their screen is slightly behind what the server sees now.
local PositionHistory = {}

type Sample = { at: number, position: Vector3 }

export type PositionHistory = {
	-- Notes where `body` is at time `at`.
	record: (body: Model, at: number, position: Vector3) -> (),
	-- Every position noted for `body` from time `since` on, oldest first.
	since: (body: Model, since: number) -> { Vector3 },
	-- Forgets everything older than `keepSeconds` before `now`, and bodies that are gone.
	prune: (now: number) -> (),
}

function PositionHistory.new(keepSeconds: number): PositionHistory
	-- Weak keys, so a removed body is forgotten by itself.
	local samples: { [Model]: { Sample } } = setmetatable({}, { __mode = "k" }) :: any

	return {
		record = function(body: Model, at: number, position: Vector3)
			local list = samples[body]
			if list == nil then
				list = {}
				samples[body] = list
			end
			table.insert(list, { at = at, position = position })
		end,
		since = function(body: Model, since: number): { Vector3 }
			local found: { Vector3 } = {}
			local list = samples[body]
			if list ~= nil then
				for _, sample in list do
					if sample.at >= since then
						table.insert(found, sample.position)
					end
				end
			end
			return found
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
