--!strict

-- The time for a window's countdowns ("New in 5h 3m", "Ends in 34d 5h"): the server's clock, as seconds since 1970,
-- moving on every second while the window is open and standing still while it is closed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Vide = require(ReplicatedStorage.Packages.Vide)

local source = Vide.source

local Clock = {}

-- A clock that ticks while `running` is true. For use inside a Vide component.
function Clock.ticking(running: () -> boolean): () -> number
	local now = source(Workspace:GetServerTimeNow())
	Vide.effect(function()
		if not running() then
			return
		end
		now(Workspace:GetServerTimeNow())
		local thread = task.spawn(function()
			while true do
				task.wait(1)
				now(Workspace:GetServerTimeNow())
			end
		end)
		Vide.cleanup(function()
			task.cancel(thread)
		end)
	end)
	return now
end

return Clock
