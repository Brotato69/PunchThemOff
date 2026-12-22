--!strict

-- The safety net for work that must keep going. If a piece of work fails, the failure is logged (with where it
-- happened) and the game carries on, instead of the thing that was doing the work stopping for good.
-- Use it around the body of every loop that runs for the whole life of the server, and around anything that is
-- only decoration and must never stop the real game.
local Log = require(script.Parent.Log)

local Safely = {}

-- Runs `work`. If it fails, the failure is logged under `area` and this returns false instead of throwing.
function Safely.run(area: string, work: () -> ()): boolean
	local problem = ""
	local ok = xpcall(work, function(message: any)
		problem = `{tostring(message)}\n{debug.traceback("", 2)}`
	end)
	if not ok then
		Log.error(area, `A step failed, and the game carried on: {problem}`)
	end
	return ok
end

-- Starts something that is not needed for the game to work (a visual effect, an extra feature). Returns what `start`
-- gives back, or nil if it failed, in which case the failure is logged under `area` and that one thing is simply off.
function Safely.attempt<T>(area: string, name: string, start: () -> T): T?
	local result: T? = nil
	local ok = Safely.run(area, function()
		result = start()
	end)
	if not ok then
		Log.error(area, `{name} could not start and is switched off`)
		return nil
	end
	return result
end

-- Runs `work` for every entry of `items`, each on its own: one that fails is logged under `area`, and the others
-- still run (one player's broken data must never stop the others' new day). Returns how many failed.
function Safely.each<K, V>(area: string, items: { [K]: V }, work: (key: K, value: V) -> ()): number
	local failed = 0
	for key, value in items do
		if not Safely.run(area, function()
			work(key, value)
		end) then
			failed += 1
		end
	end
	return failed
end

-- Runs `work` again and again, waiting `seconds` before each time, for as long as the server runs. A failing run is
-- logged and the next one still happens. Returns the thread, so it can be cancelled with `task.cancel`.
-- (`wait` is only here so tests do not have to wait for real: the game uses `task.wait`.)
function Safely.loop(area: string, seconds: number, work: () -> (), wait: ((seconds: number) -> number)?): thread
	local pause: (number) -> any = wait or task.wait
	return task.spawn(function()
		while true do
			pause(seconds)
			Safely.run(area, work)
		end
	end)
end

return Safely
