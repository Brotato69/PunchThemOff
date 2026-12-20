--!strict

-- (Taken from Bombastic.) Keeps track of which players in this server have a friend in it too (they get the friend
-- bonus). It knows nothing about Roblox: whether two players are friends comes in through `Dependencies`, so every case
-- can be tested.
--
-- A player has the bonus for as long as at least one of their friends is in the server. More friends change nothing, and
-- when the last friend leaves the bonus goes.

export type Dependencies = {
	-- Whether two players are friends. It may take a moment (Roblox is asked), so it may wait.
	areFriends: (userId: number, otherId: number) -> boolean,
	-- A player got the bonus (true) or lost it (false). Only called when it really changes.
	changed: (userId: number, hasFriend: boolean) -> (),
}

export type FriendBonusCore = {
	-- A player is in the server now. Asks about the players who were already there, so it may wait: call it in its own thread.
	join: (userId: number) -> (),
	-- A player left the server.
	leave: (userId: number) -> (),
	-- Whether the player has a friend in the server right now.
	hasFriend: (userId: number) -> boolean,
}

local FriendBonusCoreModule = {}

function FriendBonusCoreModule.new(deps: Dependencies): FriendBonusCore
	local present: { [number]: true } = {}
	-- The friends each player has in the server.
	local friendsOf: { [number]: { [number]: true } } = {}
	-- What each player was last told, so only a change is passed on.
	local told: { [number]: boolean } = {}

	local self = {} :: FriendBonusCore

	function self.hasFriend(userId: number): boolean
		local friends = friendsOf[userId]
		return friends ~= nil and next(friends) ~= nil
	end

	local function refresh(userId: number)
		local now = self.hasFriend(userId)
		if told[userId] ~= nil and told[userId] ~= now then
			told[userId] = now
			deps.changed(userId, now)
		end
	end

	function self.join(userId: number)
		if present[userId] then
			return
		end

		-- Everyone already here is asked about once. Two players who arrive together do not ask about each other twice,
		-- because only the one who arrives second sees the other.
		local others: { number } = {}
		for other in present do
			table.insert(others, other)
		end
		present[userId] = true
		friendsOf[userId] = {}
		told[userId] = false

		for _, other in others do
			local areFriends = deps.areFriends(userId, other)
			-- They may have left while Roblox was being asked.
			if not present[userId] then
				return
			end
			local mine, theirs = friendsOf[userId], friendsOf[other]
			if areFriends and present[other] and mine ~= nil and theirs ~= nil then
				mine[other] = true
				theirs[userId] = true
				refresh(userId)
				refresh(other)
			end
		end
	end

	function self.leave(userId: number)
		if not present[userId] then
			return
		end
		present[userId] = nil

		local friends = friendsOf[userId]
		friendsOf[userId] = nil
		told[userId] = nil
		if friends ~= nil then
			for friend in friends do
				local theirs = friendsOf[friend]
				if theirs ~= nil then
					theirs[userId] = nil
					refresh(friend)
				end
			end
		end
	end

	return self
end

return FriendBonusCoreModule
