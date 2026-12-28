--!strict

-- Punch-a-Pop, the lobby mini-game: 24 holes on the left half of the island, shared by everyone there. Walking into the
-- field starts a player's own round (Config.park.roundSeconds). Pops come up out of the holes, more of them the more
-- players there are, and the first valid punch on one gets its points (3 for a golden one, else 1): nobody else gets
-- anything for it. The best score is saved, a round pays a few coins, and the sign shows the best scores of the players
-- in the server. It never counts toward match stats.
--
-- The server alone decides when a pop is up and who punched it first. It only tells the screens until when each pop is
-- up, and whether it is golden (ParkRules' attributes): every screen moves and paints the pops itself (PopView), and the
-- server checks punches against the hole each pop is in.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Bodies = require(ReplicatedStorage.Shared.Game.Bodies)
local Config = require(ReplicatedStorage.Shared.Config)
local LobbyActivityRules = require(ReplicatedStorage.Shared.Game.LobbyActivityRules)
local Log = require(ReplicatedStorage.Shared.Log)
local Net = require(ReplicatedStorage.Shared.Net)
local ParkRules = require(ReplicatedStorage.Shared.Game.ParkRules)
local Phase = require(ReplicatedStorage.Shared.Game.Phase)
local Safely = require(ReplicatedStorage.Shared.Safely)
local Trove = require(ReplicatedStorage.Packages.Trove)
local PlayerDataApi = require(script.Parent.Parent.Data.PlayerDataApi)
local MatchListener = require(script.Parent.Parent.Match.MatchListener)
local Punches = require(script.Parent.Parent.Match.Punches)
local LobbyArt = require(script.Parent.LobbyArt)
local Signboard = require(script.Parent.Signboard)

-- Why a round ended: its time was up, the player's match started, or they left the game.
export type EndReason = "Time" | "Match" | "Left"

export type Options = {
	-- Records a finished round and pays the coins it earned (up to the lobby's daily limit). Nil when the player's data
	-- is not loaded.
	record: (player: Player, score: number, coins: number) -> PlayerDataApi.PopRound?,
	-- The player's saved best, for the sign (nil when their data is not loaded).
	bestOf: (player: Player) -> number?,
	-- Whether a player is in the lobby (alive, not in the match), with their data loaded.
	isLobbyPlayer: (player: Player) -> boolean,
	-- For the analytics: a round started, a round ended with this score, and a round paid coins (`balance` is the player's
	-- coins after it).
	onStarted: (player: Player) -> (),
	onRound: (player: Player, score: number, reason: string) -> (),
	onPaid: (player: Player, coins: number, balance: number) -> (),
}

export type PunchPark = {
	-- What can be punched right now (the pops that are up), for PunchService.
	bodies: () -> { Punches.Body },
	-- Whether this model is one of the pops.
	owns: (model: Model) -> boolean,
	-- Whether a punch by the player with this id would count on `model` right now.
	canHit: (attackerId: number, model: Model) -> boolean,
	-- A punch by the player with this id hit `model`. Returns whether it counted.
	hit: (attackerId: number, model: Model) -> boolean,
	-- Ends (and pays) the rounds of players who are put into a match.
	listener: MatchListener.Listener,
	-- Ends (and pays) the round of a player who is leaving, while their data can still be changed.
	leaving: (player: Player) -> (),
	stop: () -> (),
}

type Round = {
	endsAt: number,
	score: number,
}

-- One hole and the pop in it. Every time is the server's time that all screens share.
type Pop = {
	model: Model,
	-- The middle of what the glove hits while the pop is up.
	middle: Vector3,
	points: number,
	-- When it came up, and until when a punch on it counts (a moment longer than it shows; 0 once it is punched).
	upAt: number,
	countsUntil: number,
	-- From when its hole may be used again.
	freeAt: number,
}

-- How big the sign is (across, up), in studs, and how often it is brought up to date, in seconds (also right after every
-- round).
local BOARD_SIZE = Vector2.new(17, 10.4)
local BOARD_SECONDS = 5
-- A player who stood still through a whole round without a point starts no new one until they moved this far, in studs.
local MOVED = 2

local PunchPark = {}

function PunchPark.start(options: Options): PunchPark
	local settings = Config.park
	local tuning = Config.lobbyActivities
	local trove = Trove.new()
	local random = Random.new()

	local model = Instance.new("Model")
	model.Name = ParkRules.MODEL_NAME
	trove:Add(model)

	local pops: { Pop } = {}
	local byModel: { [Model]: Pop } = {}
	for index, hole in ParkRules.holes(settings) do
		local floor = ParkRules.spot(Config.lobby, hole)
		local popModel = LobbyArt.pop(floor - Vector3.yAxis * ParkRules.DEPTH)
		popModel.Name = `Pop{index}`
		popModel:SetAttribute(ParkRules.UP_UNTIL_ATTRIBUTE, 0)
		popModel:SetAttribute(ParkRules.GOLDEN_ATTRIBUTE, false)
		CollectionService:AddTag(popModel, ParkRules.POP_TAG)
		popModel.Parent = model
		local pop: Pop = {
			model = popModel,
			middle = floor + Vector3.yAxis * Config.glove.standardMiddle,
			points = 1,
			upAt = 0,
			countsUntil = 0,
			freeAt = 0,
		}
		pops[index] = pop
		byModel[popModel] = pop
	end
	local board = Signboard.build({
		name = "Board",
		floor = ParkRules.spot(Config.lobby, settings.board),
		facing = Vector3.zAxis,
		size = BOARD_SIZE,
		title = "PUNCH-A-POP",
		note = "Walk in to play! First punch wins the pop.",
		gloves = true,
	})
	board.model.Parent = model
	trove:Add(board.stop)
	model.Parent = Workspace

	local rounds: { [Player]: Round } = {}
	-- From when a player who stays in the field starts their next round.
	local nextRoundAt: { [Player]: number } = {}
	-- Where a player stood when a round without a single point ended.
	local idleAt: { [Player]: Vector3 } = {}

	local function refreshBoard()
		local entries: { Signboard.Entry } = {}
		for _, player in Players:GetPlayers() do
			local best = options.bestOf(player)
			if best ~= nil and best > 0 then
				table.insert(entries, { userId = player.UserId, name = player.DisplayName, value = best })
			end
		end
		table.sort(entries, function(a, b)
			return a.value > b.value
		end)
		for index = #entries, settings.boardSize + 1, -1 do
			table.remove(entries, index)
		end
		board.show(entries, "Set the first record!")
	end

	local function endRound(player: Player, reason: EndReason)
		local round = rounds[player]
		if round == nil then
			return
		end
		-- Taken off the list first, so nothing can end (and pay) the same round twice.
		rounds[player] = nil
		nextRoundAt[player] = Workspace:GetServerTimeNow() + tuning.popRestartSeconds
		player:SetAttribute(ParkRules.PLAYING_ATTRIBUTE, nil)

		local score = round.score
		local recorded = options.record(player, score, ParkRules.coinsFor(score, settings))
		if reason ~= "Left" then
			if recorded == nil then
				Net.parkResult:fire(player, score, score, false, 0, false)
			else
				Net.parkResult:fire(player, score, recorded.best, recorded.beaten, recorded.coins, recorded.capped)
			end
		end
		local coins = if recorded ~= nil then recorded.coins else 0
		if recorded ~= nil and coins > 0 then
			options.onPaid(player, coins, recorded.balance)
		end
		options.onRound(player, score, reason)
		Log.info("Park", `{player.Name} scored {score} in Punch-a-Pop and earned {coins} coins ({reason})`)
		refreshBoard()
	end

	local function startRound(player: Player, now: number)
		local round: Round = { endsAt = now + settings.roundSeconds, score = 0 }
		rounds[player] = round
		player:SetAttribute(ParkRules.PLAYING_ATTRIBUTE, true)
		Net.parkRound:fire(player, round.endsAt, 0)
		options.onStarted(player)
	end

	-- Where a player who may play stands in the field. Nil for anyone else.
	local function placeInField(player: Player): Vector3?
		local _, root = Bodies.living(player.Character)
		if root == nil or not LobbyActivityRules.inPopArea(root.Position) or not options.isLobbyPlayer(player) then
			return nil
		end
		return root.Position
	end

	local function comeUp(pop: Pop, now: number)
		local golden = random:NextNumber() < tuning.popGoldChance
		local upUntil = now + tuning.popVisibleSeconds
		pop.points = if golden then tuning.popGoldPoints else 1
		pop.upAt = now
		pop.countsUntil = upUntil + tuning.popGraceSeconds
		pop.freeAt = upUntil + settings.targetDownSeconds
		pop.model:SetAttribute(ParkRules.GOLDEN_ATTRIBUTE, golden)
		pop.model:SetAttribute(ParkRules.UP_UNTIL_ATTRIBUTE, upUntil)
	end

	-- Ends the rounds whose time is up, starts one for everyone who is in the field without one, and keeps enough pops up
	-- for the players there. (When fewer are needed, the extra ones simply go down when their time is up.)
	local function step()
		local now = Workspace:GetServerTimeNow()
		local playing = 0
		for _, player in Players:GetPlayers() do
			local place = placeInField(player)
			local round = rounds[player]
			if round ~= nil and now >= round.endsAt then
				endRound(player, "Time")
				if round.score == 0 and place ~= nil then
					idleAt[player] = place
				end
			end
			if place == nil then
				-- Out of the field: walking back in starts a round, whatever the last one was.
				idleAt[player] = nil
				continue
			end
			local idle: Vector3? = idleAt[player]
			if idle ~= nil and (place - idle).Magnitude >= MOVED then
				idle = nil
				idleAt[player] = nil
			end
			if rounds[player] == nil and idle == nil and now >= (nextRoundAt[player] or 0) then
				startRound(player, now)
			end
			if rounds[player] ~= nil then
				playing += 1
			end
		end

		local up = 0
		local free: { Pop } = {}
		for _, pop in pops do
			if pop.countsUntil > now then
				up += 1
			elseif now >= pop.freeAt then
				table.insert(free, pop)
			end
		end
		for _ = up + 1, LobbyActivityRules.popCount(playing, #pops) do
			local pop = if #free > 0 then table.remove(free, random:NextInteger(1, #free)) else nil
			if pop == nil then
				break
			end
			comeUp(pop, now)
		end
	end

	trove:Connect(Players.PlayerRemoving, function(player: Player)
		-- Roblox tells the listeners that a player leaves in no fixed order: when this comes before `leaving`, their data
		-- is still there and their round is paid here; when it comes after, there is no round left to pay.
		endRound(player, "Left")
		nextRoundAt[player] = nil
		idleAt[player] = nil
	end)
	trove:Add(Safely.loop("Park", tuning.lobbyCheckSeconds, step))
	trove:Add(Safely.loop("Park", BOARD_SECONDS, refreshBoard))
	refreshBoard()

	-- The round a punch by this player on this model scores in right now, if any.
	local function scoringRound(attackerId: number, candidate: Model, now: number): Round?
		local pop = byModel[candidate]
		local player = Players:GetPlayerByUserId(attackerId)
		if pop == nil or player == nil or now >= pop.countsUntil then
			return nil
		end
		local round = rounds[player]
		if round == nil or now >= round.endsAt or placeInField(player) == nil then
			return nil
		end
		return round
	end

	return {
		bodies = function(): { Punches.Body }
			local now = Workspace:GetServerTimeNow()
			-- Punches are timed on the server's own clock, the pops on the clock every screen shares.
			local ahead = now - os.clock()
			local list: { Punches.Body } = {}
			for _, pop in pops do
				local upAt, countsUntil, middle = pop.upAt, pop.countsUntil, pop.middle
				if countsUntil <= now then
					continue
				end
				table.insert(list, {
					kind = "Target",
					model = pop.model,
					during = function(from: number, to: number): { Vector3 }
						local wasUp = math.max(from, to) + ahead >= upAt and math.min(from, to) + ahead <= countsUntil
						return if wasUp then { middle } else {}
					end,
				})
			end
			return list
		end,
		owns = function(candidate: Model): boolean
			return byModel[candidate] ~= nil
		end,
		canHit = function(attackerId: number, candidate: Model): boolean
			return scoringRound(attackerId, candidate, Workspace:GetServerTimeNow()) ~= nil
		end,
		hit = function(attackerId: number, candidate: Model): boolean
			local now = Workspace:GetServerTimeNow()
			local round = scoringRound(attackerId, candidate, now)
			local pop = byModel[candidate]
			local player = Players:GetPlayerByUserId(attackerId)
			if round == nil or pop == nil or player == nil then
				return false
			end
			-- It goes down for everyone at once: a second glove in the same moment finds nothing there any more.
			pop.countsUntil = 0
			pop.freeAt = now + settings.targetDownSeconds
			candidate:SetAttribute(ParkRules.UP_UNTIL_ATTRIBUTE, 0)
			round.score += pop.points
			Net.parkRound:fire(player, round.endsAt, round.score)
			return true
		end,
		listener = {
			onStateChanged = function(state, previous)
				if state.phase ~= Phase.Intro or previous.phase == Phase.Intro then
					return
				end
				for _, userId in state.fighters do
					local player = Players:GetPlayerByUserId(userId)
					if player ~= nil then
						endRound(player, "Match")
					end
				end
			end,
		},
		leaving = function(player: Player)
			endRound(player, "Left")
		end,
		stop = function()
			trove:Destroy()
		end,
	}
end

return PunchPark
