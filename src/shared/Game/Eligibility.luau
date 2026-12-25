--!strict

-- Who can take part in the next match (adapted from Bombastic). A player can join once they have really arrived (their
-- device has loaded the game, after any pre-roll ad, and the server has loaded their saved data), have a living character
-- in the lobby and are not AFK. This is what stops a match from starting with players who are not really there.
local Eligibility = {}

export type Candidate = {
	userId: number,
	-- Whether the player's device has loaded the game (Player.Presence is Connected), and their saved data is here.
	arrived: boolean,
	-- Whether the player has a living character.
	hasLivingCharacter: boolean,
	-- Whether the player is AFK (switched themselves, or was switched for doing nothing).
	afk: boolean,
	-- Whether this is a test dummy (Studio only). Left out, it is a real player.
	isDummy: boolean?,
}

-- The players that can join, real players first and then test dummies, each in the order given. Test dummies only fill
-- in next to at least one real player, and never take a place a real player could use.
function Eligibility.userIds(candidates: { Candidate }, maxFighters: number): { number }
	local players: { number } = {}
	local dummies: { number } = {}
	for _, candidate in candidates do
		if candidate.arrived and candidate.hasLivingCharacter and not candidate.afk then
			table.insert(if candidate.isDummy == true then dummies else players, candidate.userId)
		end
	end
	if #players == 0 then
		return {}
	end
	local userIds = players
	for _, userId in dummies do
		if #userIds >= maxFighters then
			break
		end
		table.insert(userIds, userId)
	end
	return userIds
end

return Eligibility
