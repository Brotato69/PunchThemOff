--!strict

-- Notices fighters who do nothing at all in a match (adapted from Bombastic). A fighter who walks or punches is
-- playing, even if they never hit anyone. One who does neither in a whole match was idle, and one who is idle in
-- `Config.idle.matchesToAfk` matches in a row is switched to AFK, so they sit out the next ones.
--
-- It only works on plain numbers and positions (nothing from the world), so every rule can be tested.
local Config = require(script.Parent.Parent.Config)

export type IdleWatch = {
	-- A match is starting with these players in it.
	matchStarted: (userIds: { number }) -> (),
	-- The fight started (walking before it does not count).
	fightStarted: (now: number) -> (),
	-- The player was seen here, now.
	observe: (userId: number, position: Vector3, now: number) -> (),
	-- The player punched.
	punched: (userId: number) -> (),
	-- The match is over. Returns the players who have now been idle too many matches in a row. Each is reported once
	-- and starts counting again from nothing.
	matchEnded: () -> { number },
	-- The player left the server.
	forget: (userId: number) -> (),
}

local IdleWatch = {}

function IdleWatch.new(settings: Config.IdleSettings): IdleWatch
	local fightStartedAt: number? = nil
	-- The players in the match, and whether each did something in it.
	local didSomething: { [number]: boolean } = {}
	-- Where each player stood once the fight had settled.
	local anchors: { [number]: Vector3 } = {}
	-- In how many matches in a row each player did nothing.
	local idleMatches: { [number]: number } = {}

	local self = {} :: IdleWatch

	function self.matchStarted(userIds: { number })
		fightStartedAt = nil
		table.clear(didSomething)
		table.clear(anchors)
		for _, userId in userIds do
			didSomething[userId] = false
		end
	end

	function self.fightStarted(now: number)
		fightStartedAt = now
		table.clear(anchors)
	end

	function self.observe(userId: number, position: Vector3, now: number)
		if didSomething[userId] ~= false or fightStartedAt == nil or now - fightStartedAt < settings.settleSeconds then
			return
		end
		local anchor: Vector3? = anchors[userId]
		if anchor == nil then
			anchors[userId] = position
		elseif (position - anchor).Magnitude >= settings.moveStuds then
			didSomething[userId] = true
		end
	end

	function self.punched(userId: number)
		if didSomething[userId] ~= nil then
			didSomething[userId] = true
		end
	end

	function self.matchEnded(): { number }
		local nowAfk: { number } = {}
		-- A match that ended before the fight started (everyone else left during the 3-2-1) says nothing about anyone.
		if fightStartedAt ~= nil then
			for userId, did in didSomething do
				if did then
					idleMatches[userId] = 0
					continue
				end
				local count = (idleMatches[userId] or 0) + 1
				if count >= settings.matchesToAfk then
					idleMatches[userId] = 0
					table.insert(nowAfk, userId)
				else
					idleMatches[userId] = count
				end
			end
		end
		table.sort(nowAfk)
		table.clear(didSomething)
		table.clear(anchors)
		fightStartedAt = nil
		return nowAfk
	end

	function self.forget(userId: number)
		didSomething[userId] = nil
		anchors[userId] = nil
		idleMatches[userId] = nil
	end

	return self
end

return IdleWatch
