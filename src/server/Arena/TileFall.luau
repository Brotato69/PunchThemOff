--!strict

-- Makes the arena's tiles fall during a fight, on a schedule drawn fresh for every fight (TileSchedule): each section
-- flashes and shakes on every screen for a few seconds, then drops into the water. When the fight ends, nothing more
-- falls and the warnings go away; the whole platform is put back before the next match (MatchFlow).
--
-- The falling is what makes every fight end, so nothing may stop it: a tile that fails to drop is taken away at the same
-- moment instead, never keeps another one up, and whatever is still there after the last drop goes too.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Log = require(ReplicatedStorage.Shared.Log)
local Phase = require(ReplicatedStorage.Shared.Game.Phase)
local Safely = require(ReplicatedStorage.Shared.Safely)
local TileSchedule = require(ReplicatedStorage.Shared.Game.TileSchedule)
local MatchListener = require(script.Parent.Parent.Match.MatchListener)
local Arena = require(script.Parent.Arena)

local TileFall = {}

export type TileFall = {
	-- Starts the falling at "GO!" and stops it when the fight ends.
	listener: MatchListener.Listener,
	stop: () -> (),
}

-- `random` draws each fight's schedule (a fresh one unless given, for tests).
function TileFall.new(arena: Arena.Arena, random: Random?): TileFall
	local draw = random or Random.new()
	local running: thread? = nil

	local function halt()
		local thread = running
		running = nil
		if thread ~= nil and thread ~= coroutine.running() then
			task.cancel(thread)
		end
		arena.calmTiles()
	end

	-- Drops a tile, or takes it away if it cannot drop.
	local function drop(id: string)
		local dropped = Safely.run("Tiles", function()
			arena.dropTile(id)
		end)
		if not dropped then
			Log.warn("Tiles", `{id} could not drop, so it is taken away`)
			arena.removeTile(id)
		end
	end

	-- Carries out one fight's schedule, counting from `startedAt` (os.clock() at "GO!").
	local function run(startedAt: number)
		local settings = Config.tiles
		local steps = TileSchedule.build(Config.arena.rings, settings, draw)
		for _, event in TileSchedule.events(steps, settings.warnSeconds) do
			local wait = startedAt + event.at - os.clock()
			if wait > 0 then
				task.wait(wait)
			end
			if event.kind == "Warn" then
				-- Screens count down to the drop by the server's clock, which they all share.
				local dropsAt = Workspace:GetServerTimeNow() + math.max(0, startedAt + event.dropsAt - os.clock())
				Safely.each("Tiles", event.tiles, function(_: number, id: string)
					arena.warnTile(id, dropsAt)
				end)
			else
				Safely.each("Tiles", event.tiles, function(_: number, id: string)
					drop(id)
				end)
				Log.debug("Tiles", `{table.concat(event.tiles, " and ")} fell at {event.at} s`)
			end
		end
		Safely.each("Tiles", arena.tileIds(), function(_: number, id: string)
			Log.warn("Tiles", `{id} had not fallen, so it is taken away`)
			arena.removeTile(id)
		end)

		-- Nobody has anything left to stand on. If the fight still goes on a while from now, something is wrong. That is
		-- only written down: who wins is never made up.
		task.wait(settings.stuckAfterSeconds)
		Log.error(
			"Tiles",
			`The fight is stuck: it still goes on {settings.stuckAfterSeconds} s after the last tile fell`
		)
		running = nil
	end

	return {
		listener = {
			onStateChanged = function(state, previous)
				if state.phase == Phase.Fight and previous.phase ~= Phase.Fight then
					halt()
					local startedAt = os.clock()
					running = task.spawn(function()
						Safely.run("Tiles", function()
							run(startedAt)
						end)
					end)
				elseif state.phase ~= Phase.Fight and previous.phase == Phase.Fight then
					halt()
				end
			end,
		},
		stop = halt,
	}
end

return TileFall
