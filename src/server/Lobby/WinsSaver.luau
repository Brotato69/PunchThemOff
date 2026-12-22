--!strict

-- Saves weekly wins to the leaderboard's store, and keeps any it could not save (Roblox's data service failed for a
-- moment) to try again: every time the board is read (once a minute) and when the server closes. Wins kept for one
-- player add up. A kept win is only given up once its week is over, since that week's board is gone by then.
-- Works on any store, so it can be tested with one that fails.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(ReplicatedStorage.Shared.Log)
local WeeklyWins = require(script.Parent.WeeklyWins)

-- Changes one player's score with `change` (given the stored score, or nil). Returns the new score, or nil if it could
-- not be saved (see WinsBoard.Store).
export type Update = (key: string, change: (stored: unknown) -> number) -> number?

export type WinsSaver = {
	-- The player with this user id won a match in `week`. Saves it (this waits for Roblox) together with any of their
	-- wins still kept. Returns the score saved, or nil if the wins are kept to try again.
	win: (userId: number, week: number) -> number?,
	-- Tries again to save every win kept. `week` is the week now: wins kept from an earlier week are given up.
	retry: (week: number) -> (),
	-- How many wins are kept for this player, and the week they are for (0 and 0 for none).
	kept: (userId: number) -> (number, number),
}

type Kept = { week: number, wins: number }

local WinsSaver = {}

function WinsSaver.new(update: Update): WinsSaver
	local owed: { [number]: Kept } = {}

	-- Keeps wins for later, on top of any kept already. Kept wins of an earlier week make way for a later week's.
	local function keep(userId: number, week: number, wins: number)
		local kept = owed[userId]
		if kept == nil or kept.week < week then
			owed[userId] = { week = week, wins = wins }
		elseif kept.week == week then
			kept.wins += wins
		end
	end

	-- Saves the wins kept for one player. Returns the new score, or nil if they are kept again (or were given up).
	local function save(userId: number, week: number): number?
		local kept = owed[userId]
		if kept == nil then
			return nil
		end
		owed[userId] = nil
		if kept.week < week then
			Log.warn("Board", `{kept.wins} weekly wins of user {userId} could not be saved before their week ended`)
			return nil
		end
		local score = update(tostring(userId), function(stored: unknown): number
			return WeeklyWins.afterWins(stored, kept.week, kept.wins)
		end)
		if score == nil then
			-- (More wins may have been kept while this one waited for Roblox.)
			keep(userId, kept.week, kept.wins)
			Log.warn("Board", `Could not save {kept.wins} weekly wins of user {userId}: trying again later`)
		end
		return score
	end

	return {
		win = function(userId: number, week: number): number?
			keep(userId, week, 1)
			return save(userId, week)
		end,
		retry = function(week: number)
			local userIds: { number } = {}
			for userId in owed do
				table.insert(userIds, userId)
			end
			for _, userId in userIds do
				save(userId, week)
			end
		end,
		kept = function(userId: number): (number, number)
			local kept = owed[userId]
			if kept == nil then
				return 0, 0
			end
			return kept.wins, kept.week
		end,
	}
end

return WinsSaver
