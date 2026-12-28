--!strict

-- The weekly wins leaderboard in the lobby: a sign with the players who won the most matches this week, in every
-- server. A new week starts every Monday at 00:00 UTC. The wins are kept in an ordered data store, one score per player
-- under their user id (see WeeklyWins), so Roblox's right-to-be-forgotten deletions can find them. In Studio they are
-- kept in memory instead, so testing never puts anything on the live board. A draw is nobody's win, and test fighters
-- never count. A win that cannot be saved at once (Roblox's data service failing) is kept and saved later (WinsSaver).
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserService = game:GetService("UserService")
local Workspace = game:GetService("Workspace")

local Calendar = require(ReplicatedStorage.Shared.Game.Calendar)
local Config = require(ReplicatedStorage.Shared.Config)
local Feed = require(ReplicatedStorage.Shared.Game.Feed)
local Log = require(ReplicatedStorage.Shared.Log)
local MatchMachine = require(ReplicatedStorage.Shared.Game.MatchMachine)
local Phase = require(ReplicatedStorage.Shared.Game.Phase)
local Safely = require(ReplicatedStorage.Shared.Safely)
local Trove = require(ReplicatedStorage.Packages.Trove)
local Signboard = require(script.Parent.Signboard)
local WeeklyWins = require(script.Parent.WeeklyWins)
local WinsSaver = require(script.Parent.WinsSaver)

-- Where the scores are kept: the ordered data store, or memory in Studio. Both may wait (yield).
export type Store = {
	-- Changes one player's score with `change` (given the stored score, or nil). Returns the new score, or nil if it
	-- could not be saved.
	update: (key: string, change: (stored: unknown) -> number) -> number?,
	-- The `count` highest scores from `low` to `high`, best first. Nil if they could not be read.
	top: (count: number, low: number, high: number) -> { WeeklyWins.Entry }?,
}

export type Options = {
	-- Whether this user id belongs to a test fighter.
	isTestFighter: (userId: number) -> boolean,
}

export type WinsBoard = {
	onStateChanged: (state: MatchMachine.State, previous: MatchMachine.State) -> (),
	stop: () -> (),
}

local MAX_NAME_LENGTH = 16
-- Big enough that each of its ten lines is about as tall as one on the Punch Park board.
local BOARD_SIZE = Vector2.new(11, 12)
local UNKNOWN_NAME = "Player"

local WinsBoardModule = {}

-- Scores kept in memory, for Studio (and tests).
function WinsBoardModule.memoryStore(): Store
	local scores: { [string]: number } = {}
	return {
		update = function(key: string, change: (stored: unknown) -> number): number?
			local score = change(scores[key])
			scores[key] = score
			return score
		end,
		top = function(count: number, low: number, high: number): { WeeklyWins.Entry }?
			local entries: { WeeklyWins.Entry } = {}
			for key, value in scores do
				if value >= low and value <= high then
					table.insert(entries, { key = key, value = value })
				end
			end
			table.sort(entries, function(a, b)
				return a.value > b.value
			end)
			local best: { WeeklyWins.Entry } = {}
			for index = 1, math.min(count, #entries) do
				table.insert(best, entries[index])
			end
			return best
		end,
	}
end

-- Scores kept in Roblox's ordered data store, shared by every server.
local function orderedStore(name: string): Store
	local store = DataStoreService:GetOrderedDataStore(name)
	return {
		update = function(key: string, change: (stored: unknown) -> number): number?
			local score: number? = nil
			local ok = Safely.run("Board", function()
				local result = store:UpdateAsync(key, function(stored: unknown): number
					return change(stored)
				end)
				score = if typeof(result) == "number" then result else nil
			end)
			return if ok then score else nil
		end,
		top = function(count: number, low: number, high: number): { WeeklyWins.Entry }?
			local entries: { WeeklyWins.Entry }? = nil
			Safely.run("Board", function()
				local page = store:GetSortedAsync(false, count, low, high):GetCurrentPage()
				local read: { WeeklyWins.Entry } = {}
				for _, item in page do
					if typeof(item.key) == "string" and typeof(item.value) == "number" then
						table.insert(read, { key = item.key, value = item.value })
					end
				end
				entries = read
			end)
			return entries
		end,
	}
end

function WinsBoardModule.start(options: Options): WinsBoard
	local settings = Config.leaderboard
	local lobby = Config.lobby
	local trove = Trove.new()
	local store = if RunService:IsStudio() then WinsBoardModule.memoryStore() else orderedStore(settings.storeName)

	local bay = Workspace:FindFirstChild("GloveBay")
	local authored = if bay then bay:FindFirstChild("Leaderboard") else nil
	local marker = if authored then authored:FindFirstChild("BoardAnchor") else nil
	local anchor = if marker and marker:IsA("BasePart") then marker else nil
	local floor = if anchor then anchor.Position else lobby.center + lobby.leaderboardOffset
	local board = Signboard.build({
		name = "WeeklyWinsBoard",
		floor = floor,
		facing = if anchor then anchor.CFrame.LookVector else lobby.center + lobby.spawnOffset - floor,
		size = BOARD_SIZE,
		title = "WEEKLY WINS",
		subtitle = "",
		titleHeight = 1.8,
		subtitleHeight = 0.9,
		lineCount = settings.rows,
	})
	board.lines[1].Text = "Loading..."
	board.model.Parent = if anchor and authored then authored else Workspace
	trove:Add(board.model)

	-- Display names, kept once known. Players in this server are named from their Player.
	local names: { [number]: string } = {}
	local function lookUpNames(rows: { WeeklyWins.Row })
		local missing: { number } = {}
		for _, row in rows do
			local player = Players:GetPlayerByUserId(row.userId)
			if player ~= nil then
				names[row.userId] = player.DisplayName
			elseif names[row.userId] == nil then
				table.insert(missing, row.userId)
			end
		end
		if #missing == 0 then
			return
		end
		Safely.run("Board", function()
			for _, info in UserService:GetUserInfosByUserIdsAsync(missing) do
				names[info.Id] = info.DisplayName
			end
		end)
	end

	local function show()
		local now = os.time()
		local week = Calendar.weekOf(now)
		board.subtitle.Text = WeeklyWins.resetText(Calendar.weekStartsAt(week + 1) - now)
		local low, high = WeeklyWins.range(week)
		local entries = store.top(settings.rows, low, high)
		if entries == nil then
			-- Keep what the board showed before; the next read tries again.
			return
		end
		local rows = WeeklyWins.rows(entries, week)
		lookUpNames(rows)
		for index, label in board.lines do
			local row = rows[index]
			label.Text = if row ~= nil
				then `{index}. {Feed.shortName(names[row.userId] or UNKNOWN_NAME, MAX_NAME_LENGTH)}   {row.wins}`
				elseif index == 1 then "Win a match to get on the board!"
				else ""
		end
	end

	-- One read at a time: a read asked for while another is busy happens right after it.
	local reading = false
	local readAgain = false
	local function refresh()
		if reading then
			readAgain = true
			return
		end
		reading = true
		repeat
			readAgain = false
			Safely.run("Board", show)
		until not readAgain
		reading = false
	end

	local saver = WinsSaver.new(store.update)

	-- Counts a win for this user id (also when they left the game just after winning).
	local function countWin(userId: number)
		local score = saver.win(userId, Calendar.weekOf(os.time()))
		if score ~= nil then
			local player = Players:GetPlayerByUserId(userId)
			local name = if player ~= nil then player.Name else `user {userId}`
			local scoreWeek, wins = WeeklyWins.decode(score)
			Log.info("Board", `{name} has {wins} {if wins == 1 then "win" else "wins"} in week {scoreWeek}`)
		end
		refresh()
	end

	trove:Add(task.spawn(refresh))
	-- Once a minute: wins that could not be saved before are tried again, and the board is read.
	trove:Add(Safely.loop("Board", settings.refreshSeconds, function()
		saver.retry(Calendar.weekOf(os.time()))
		refresh()
	end))
	-- A server that closes tries once more to save the wins it still keeps.
	game:BindToClose(function()
		Safely.run("Board", function()
			saver.retry(Calendar.weekOf(os.time()))
		end)
	end)

	return {
		onStateChanged = function(state: MatchMachine.State, previous: MatchMachine.State)
			if state.phase ~= Phase.Winner or previous.phase == Phase.Winner then
				return
			end
			local winner = state.winner
			if winner == nil or options.isTestFighter(winner) then
				return
			end
			-- Saving waits for Roblox, and the match must not.
			task.spawn(Safely.run, "Board", function()
				countWin(winner)
			end)
		end,
		stop = function()
			trove:Destroy()
		end,
	}
end

return WinsBoardModule
