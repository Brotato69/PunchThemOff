--!strict

-- Notices fighters who do nothing at all in a match (adapted from Bombastic). A fighter who walks or punches during the
-- fight took part, even if they never hit anyone, and the match pays them for it. One who does neither in a whole match
-- was idle, and one who is idle in `Config.idle.matchesToAfk` matches in a row is switched to AFK, so they sit out the
-- next ones. Being thrown by a punch is not walking, and only moving along the ground counts: falling with a tile or
-- jumping on the spot is not walking either.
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
	-- A hit threw the player: where they land is not where they walked to, so the next look starts measuring again.
	pushed: (userId: number) -> (),
	-- The player punched.
	punched: (userId: number) -> (),
	-- Whether the player walked or punched during the fight of the current match (or the one that just ended).
	tookPart: (userId: number) -> boolean,
	-- The match is over. Returns the players who have now been idle too many matches in a row. Each is reported once
	-- and starts counting again from nothing.
	matchEnded: () -> { number },
	-- The player left the server. What they did in the current match is still known until it ends (their payout asks).
	forget: (userId: number) -> (),
}

local IdleWatch = {}

function IdleWatch.new(settings: Config.IdleSettings): IdleWatch
	local fightStartedAt: number? = nil
	-- The players in the match, and whether each did something in it. Kept until the next match starts.
	local didSomething: { [number]: boolean } = {}
	-- Players in the match who left the server.
	local gone: { [number]: boolean } = {}
	-- Where each player stood when the measuring (re)started.
	local anchors: { [number]: Vector3 } = {}
	-- In how many matches in a row each player did nothing.
	local idleMatches: { [number]: number } = {}

	local self = {} :: IdleWatch

	function self.matchStarted(userIds: { number })
		fightStartedAt = nil
		table.clear(didSomething)
		table.clear(gone)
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
		elseif Vector3.new(position.X - anchor.X, 0, position.Z - anchor.Z).Magnitude >= settings.moveStuds then
			didSomething[userId] = true
		end
	end

	function self.pushed(userId: number)
		anchors[userId] = nil
	end

	function self.punched(userId: number)
		if didSomething[userId] ~= nil and fightStartedAt ~= nil then
			didSomething[userId] = true
		end
	end

	function self.tookPart(userId: number): boolean
		return didSomething[userId] == true
	end

	function self.matchEnded(): { number }
		local nowAfk: { number } = {}
		-- A match that ended before the fight started (everyone else left during the 3-2-1) says nothing about anyone.
		if fightStartedAt ~= nil then
			for userId, did in didSomething do
				if gone[userId] then
					continue
				end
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
		table.clear(anchors)
		fightStartedAt = nil
		return nowAfk
	end

	function self.forget(userId: number)
		gone[userId] = true
		anchors[userId] = nil
		idleMatches[userId] = nil
	end

	return self
end

return IdleWatch
