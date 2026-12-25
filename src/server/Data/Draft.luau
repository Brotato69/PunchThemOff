--!strict

-- Changes a player's saved data all at once, or not at all. The change is first worked out on a copy, and only when all
-- of it worked does the outcome go into the real data. So a mistake halfway can never leave a player with half a match
-- payout, or with a Robux purchase that was paid but not written down (Roblox would offer that one again, and it would be
-- paid twice).
local Draft = {}

-- A copy of `value`, and of every table inside it. (Saved data holds only tables, numbers, texts and switches.)
local function copyOf(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy: { [any]: any } = {}
	for key, inner in value do
		copy[key] = copyOf(inner)
	end
	return copy
end

-- Lets `work` change a copy of `data`, then puts the outcome in `data` itself and returns what `work` returned. If `work`
-- fails, its error is passed on and `data` is exactly as it was.
function Draft.change<D, R>(data: D, work: (draft: D) -> R): R
	local draft: any = copyOf(data)
	local result = work(draft)
	local real: any = data
	for key in real do
		if draft[key] == nil then
			real[key] = nil
		end
	end
	for key, value in draft do
		real[key] = value
	end
	return result
end

return Draft
