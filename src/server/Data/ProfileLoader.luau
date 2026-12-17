--!strict

-- (Taken from Bombastic.) Gets one player's saved data ready, however Roblox's data service behaves. Starting a
-- session can fail in ways that throw an error instead of returning nothing (for example when a player leaves and comes
-- back so fast that their earlier session has not ended yet). An error nobody catches would leave that player in the
-- game with no data and no message, so every failure is caught here, tried again a few times, and then reported as
-- "no data" for the caller to tell the player.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(ReplicatedStorage.Shared.Log)
local Safely = require(ReplicatedStorage.Shared.Safely)

export type Options<P> = {
	-- Name for the log.
	who: string,
	-- Asks for the player's data. Returns nil when it will not be given (another server holds it, the server is shutting
	-- down, or the player left meanwhile). May throw.
	start: () -> P?,
	-- Makes freshly loaded data ready to use. May throw.
	prepare: (profile: P) -> (),
	-- Lets go of data that was loaded but cannot be used.
	release: (profile: P) -> (),
	-- Whether the player is still in the server. Nothing more is tried for a player who left.
	stillHere: () -> boolean,
	-- How many times to try, and how long to wait between two tries.
	attempts: number,
	retrySeconds: number,
	-- Only tests give this: the game uses `task.wait`.
	wait: ((seconds: number) -> any)?,
}

local ProfileLoader = {}

-- The player's data, ready to use, or nil if it could not be had.
function ProfileLoader.load<P>(options: Options<P>): P?
	local pause: (number) -> any = options.wait or task.wait

	for attempt = 1, options.attempts do
		if not options.stillHere() then
			return nil
		end

		local started, result = pcall(options.start)
		if started then
			local profile = result :: P?
			if profile == nil then
				-- A "no" from the data service is final: trying again would not change it.
				return nil
			end

			local prepared = Safely.run("Data", function()
				options.prepare(profile)
			end)
			if prepared then
				return profile
			end

			-- Data that cannot be made ready is not used, and not left locked either.
			Log.error("Data", `{options.who}'s data could not be made ready, so it is not used`)
			Safely.run("Data", function()
				options.release(profile)
			end)
			return nil
		end

		Log.warn("Data", `Loading {options.who}'s data failed (try {attempt} of {options.attempts}): {result}`)
		if attempt < options.attempts then
			pause(options.retrySeconds)
		end
	end
	return nil
end

return ProfileLoader
