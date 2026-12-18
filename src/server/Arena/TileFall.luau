--!strict

-- Makes the arena's tiles fall during a fight, on a schedule drawn fresh for every fight (TileSchedule): each section
-- flashes and shakes on every screen for a few seconds, then drops into the water. When the fight ends, nothing more
-- falls and the warnings go away; the whole platform is put back before the next match (MatchFlow).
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

	-- Carries out one fight's schedule, counting from `startedAt` (os.clock() at "GO!").
	local function run(startedAt: number)
		local settings = Config.tiles
		local steps = TileSchedule.build(Config.arena.rings, settings, draw)
		for _, event in TileSchedule.events(steps, settings.warnSeconds) do
			local wait = startedAt + event.at - os.clock()
			if wait > 0 then
				task.wait(wait)
			end
			Safely.run("Tiles", function()
				if event.kind == "Warn" then
					-- Screens count down to the drop by the server's clock, which they all share.
					local dropsAt = Workspace:GetServerTimeNow() + math.max(0, startedAt + event.dropsAt - os.clock())
					for _, id in event.tiles do
						arena.warnTile(id, dropsAt)
					end
				else
					for _, id in event.tiles do
						arena.dropTile(id)
					end
					Log.debug("Tiles", `{table.concat(event.tiles, " and ")} fell at {event.at} s`)
				end
			end)
		end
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
