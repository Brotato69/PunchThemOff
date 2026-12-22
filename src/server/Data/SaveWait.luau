--!strict

-- Waits until something is in a player's saved data, asking for a save now and then, for as long as the player's data
-- session lasts (a Robux purchase is only reported as paid once it is saved). Roblox accepts the answer however late
-- it comes, and only offers an unanswered purchase again when the player buys something else or rejoins, so waiting
-- for the session is right. But while Roblox's data service is failing, asking for a save every few seconds only
-- piles up requests: so the gap between asks doubles, up to a limit. Plain functions, so it can be tested.
local SaveWait = {}

export type Deps = {
	-- Whether the player's data session is still going (ProfileStore's Profile:IsActive()).
	isActive: () -> boolean,
	-- Whether what is waited for is in the saved data now.
	isSaved: () -> boolean,
	-- Asks for a save. Returns false if it is too soon after the last one (see `spaced`): it is asked again a moment
	-- later.
	save: () -> boolean,
	-- Waits this many seconds (task.wait in the game).
	wait: (seconds: number) -> (),
	-- The time now, in seconds (os.clock in the game).
	now: () -> number,
}

export type Timing = {
	-- How often to look whether it is saved, in seconds.
	pollSeconds: number,
	-- How long the first save gets before another is asked for, and the longest gap between two asks, in seconds.
	firstRetrySeconds: number,
	maxRetrySeconds: number,
}

-- Waits until `deps.isSaved()`, asking for a save at once and then again after `firstRetrySeconds`, twice that, and
-- so on up to `maxRetrySeconds`. Returns true once it is saved, or false if the session ended first.
function SaveWait.untilSaved(deps: Deps, timing: Timing): boolean
	local gap = timing.firstRetrySeconds
	local nextAsk = deps.now()
	while deps.isActive() do
		if deps.isSaved() then
			return true
		end
		if deps.now() >= nextAsk and deps.save() then
			nextAsk = deps.now() + gap
			gap = math.min(gap * 2, timing.maxRetrySeconds)
		end
		deps.wait(timing.pollSeconds)
	end
	return false
end

-- Makes a function that asks for a save, unless one was asked for less than `gapSeconds` ago (Roblox allows one write
-- to the same player's data every 6 seconds). Several purchases waiting at once then share the saves. The function
-- returns whether it asked.
function SaveWait.spaced(save: () -> (), gapSeconds: number, now: () -> number): () -> boolean
	local lastAsk: number? = nil
	return function(): boolean
		local time = now()
		if lastAsk ~= nil and time - lastAsk < gapSeconds then
			return false
		end
		lastAsk = time
		save()
		return true
	end
end

return SaveWait
