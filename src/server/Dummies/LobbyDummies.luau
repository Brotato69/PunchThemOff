--!strict

-- The dummies that hop around on the right side of the lobby, for anyone who waits there to practise on. They take
-- damage and are thrown like players, but they never hit anyone and are never in a match. Whoever punches one into the
-- water gets a few coins. Now and then a golden one comes along for a while: when it is knocked off, everyone who hit
-- it shares in the reward, and the last one to hit it gets more. The coins count toward the lobby's daily limit.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AvatarGeometry = require(ReplicatedStorage.Shared.Game.AvatarGeometry)
local Bodies = require(ReplicatedStorage.Shared.Game.Bodies)
local Config = require(ReplicatedStorage.Shared.Config)
local Damages = require(ReplicatedStorage.Shared.Game.Damages)
local LobbyActivityRules = require(ReplicatedStorage.Shared.Game.LobbyActivityRules)
local Log = require(ReplicatedStorage.Shared.Log)
local Net = require(ReplicatedStorage.Shared.Net)
local Safely = require(ReplicatedStorage.Shared.Safely)
local WaterRules = require(ReplicatedStorage.Shared.Game.WaterRules)
local PlayerDataApi = require(script.Parent.Parent.Data.PlayerDataApi)
local LobbyArt = require(script.Parent.Parent.Lobby.LobbyArt)
local Dummy = require(script.Parent.Dummy)
local HopMoves = require(script.Parent.HopMoves)

export type Options = {
	-- The height of the water's surface.
	waterTop: number,
	data: PlayerDataApi.PlayerData,
	-- Whether a player is in the lobby (alive, not in the match), with their data loaded.
	isLobbyPlayer: (player: Player) -> boolean,
	-- Whether a body is down (thrown, lying, or getting up).
	isDown: (body: Model) -> boolean,
	-- Sets the damage kept under a body's id back to 0%.
	resetDamage: (bodyId: string) -> (),
	-- For the analytics: a dummy paid a player coins (`balance`: what they have after it), and a player had a share in
	-- knocking one off.
	onReward: (player: Player, kind: string, coins: number, balance: number) -> (),
	onDefeat: (player: Player, rare: boolean, last: boolean) -> (),
}

export type LobbyDummies = {
	-- Whether this body is one of the hopping dummies.
	owns: (body: Model) -> boolean,
	-- Whether a punch by the player with this id would count on this dummy right now.
	canHit: (attackerId: number, body: Model) -> boolean,
	-- That player's punch hit it, so they share in it when it falls.
	recordHit: (attackerId: number, body: Model) -> (),
	-- Studio tests only: the golden dummy comes at the next look at the lobby.
	callGolden: () -> (),
}

-- A player in the lobby: their body, and whether they still stand at their own training dummy.
type Here = {
	root: BasePart,
	learning: boolean,
}

type Entry = {
	body: Model,
	bodyId: string,
	rare: boolean,
	moves: HopMoves.HopMoves,
	-- Where it stands or lies, or is hopping to.
	spot: Vector3,
	-- When each player hit it last (os.clock()), and who hit it last of all.
	hits: { [number]: number },
	last: number?,
	nextHopAt: number,
	-- When it leaves by itself.
	leavesAt: number,
}

-- A dummy that was knocked off stays in the water this long, so every screen shows its splash, in seconds.
local SINK_SECONDS = 1
-- A dummy that lands on the arena, or this close around it, counts as knocked off too, in studs.
local ARENA_MARGIN = 10
-- A new dummy does not appear this close to a player, in studs, and no dummy goes and stands in a new player's view of
-- their training dummy. A dummy tries this many spots at each look at the lobby.
local PLAYER_ROOM = 5
local SPOT_TRIES = 30

local NORMAL: Dummy.Look = {
	displayName = "",
	skin = LobbyArt.DUMMY_SKIN,
	shirt = LobbyArt.DUMMY_SHIRT,
	pants = LobbyArt.DUMMY_SKIN,
}
local GOLDEN: Dummy.Look = {
	displayName = "Golden dummy!",
	skin = LobbyArt.GOLD,
	shirt = LobbyArt.GOLD,
	pants = LobbyArt.GOLD,
}

local LobbyDummies = {}

function LobbyDummies.start(options: Options): LobbyDummies
	local tuning = Config.lobbyActivities
	local random = Random.new()
	-- The dummies by their place on the list: 1 to `roamingCount`, and one more for the golden one.
	local entries: { [number]: Entry } = {}
	local byBody: { [Model]: Entry } = {}
	local rareSlot = tuning.roamingCount + 1
	local function nextRare(now: number): number
		return now + random:NextNumber(tuning.rareMinSeconds, tuning.rareMaxSeconds)
	end
	-- From when each of them may come (back).
	local nextAt: { [number]: number } = { [rareSlot] = nextRare(os.clock()) }

	-- A spot on the floor where they hop around.
	local function randomSpot(): Vector3
		local middle, half = tuning.roamingCenter, tuning.roamingHalfSize
		return Config.lobby.center
			+ Vector3.new(
				middle.X + random:NextNumber(-half.X, half.X),
				0,
				middle.Y + random:NextNumber(-half.Y, half.Y)
			)
	end

	-- The players in the lobby.
	local function playersHere(): { Here }
		local list: { Here } = {}
		for _, player in Players:GetPlayers() do
			local _, root = Bodies.living(player.Character)
			if root ~= nil and options.isLobbyPlayer(player) then
				local learning = player:GetAttribute(LobbyActivityRules.TUTORIAL_ATTRIBUTE) ~= nil
				table.insert(list, { root = root, learning = learning })
			end
		end
		return list
	end

	-- Whether a spot is out of every player's way: this far from them, and not in their view of their training dummy.
	local function isFree(spot: Vector3, players: { Here }, room: number): boolean
		for _, here in players do
			local at = here.root.Position
			local apart = (at - spot) * Vector3.new(1, 0, 1)
			if apart.Magnitude < room or (here.learning and LobbyActivityRules.inTutorialView(at, spot)) then
				return false
			end
		end
		return true
	end

	-- Whether the dummy with this place on the list can hop from one spot to another (or appear on it, without a `from`)
	-- without coming too close to the other dummies, wherever they are on their way.
	local function leavesRoom(slot: number, from: Vector3?, to: Vector3): boolean
		for otherSlot, other in entries do
			if otherSlot == slot then
				continue
			end
			local _, root = Bodies.living(other.body)
			local at = if root ~= nil then root.Position else other.spot
			if not LobbyActivityRules.leavesRoom(from, to, at, other.spot) then
				return false
			end
		end
		return true
	end

	-- A spot for this dummy to hop to from where it is (or to appear at, without a `from`): out of the way of the other
	-- dummies, and of the players. Nil when there is none in these tries: then it waits for the next look. Only when
	-- everything is in the players' way, and so is the dummy itself, it goes to a spot that is.
	local function openSpot(slot: number, players: { Here }, room: number, from: Vector3?): Vector3?
		local clear: Vector3? = nil
		local anyFree = from ~= nil and isFree(from, players, room)
		for _ = 1, SPOT_TRIES do
			local spot = randomSpot()
			if from ~= nil and ((spot - from) * Vector3.new(1, 0, 1)).Magnitude < tuning.roamingLeastHop then
				continue
			end
			local free = isFree(spot, players, room)
			anyFree = anyFree or free
			if not leavesRoom(slot, from, spot) then
				continue
			elseif free then
				return spot
			end
			clear = clear or spot
		end
		return if anyFree then nil else clear
	end

	local function add(slot: number, players: { Here })
		local rare = slot == rareSlot
		local bodyId = LobbyActivityRules.hoppingDummyId(slot)
		local spot = openSpot(slot, players, PLAYER_ROOM)
		if spot == nil then
			return
		end
		local floor = CFrame.new(spot) * CFrame.Angles(0, random:NextNumber(0, 2 * math.pi), 0)
		local body = Dummy.build({
			look = if rare then GOLDEN else NORMAL,
			name = if rare then "GoldenDummy" else `HopDummy{slot}`,
			bodyId = bodyId,
			place = function(hipHeight: number, rootHeight: number): CFrame
				return floor + Vector3.yAxis * (hipHeight + rootHeight / 2)
			end,
		})
		local humanoid = Bodies.living(body)
		if humanoid == nil then
			body:Destroy()
			return
		end
		humanoid.WalkSpeed = tuning.roamingWalkSpeed
		humanoid.UseJumpPower = false
		humanoid.JumpHeight = tuning.roamingJumpHeight
		body:SetAttribute(Damages.HIDES_ZERO_ATTRIBUTE, true)
		Safely.run("LobbyArt", function()
			LobbyArt.dressDummy(body, rare)
		end)
		Dummy.keepWithServer(body)
		options.resetDamage(bodyId)
		local now = os.clock()
		local entry: Entry = {
			body = body,
			bodyId = bodyId,
			rare = rare,
			moves = HopMoves.new(body, humanoid),
			spot = spot,
			hits = {},
			last = nil,
			nextHopAt = now,
			leavesAt = if rare then now + tuning.rareLifetimeSeconds else math.huge,
		}
		entries[slot] = entry
		byBody[body] = entry
		if rare then
			Log.info("Lobby", "The golden dummy is here")
		end
	end

	-- Pays everyone who has a share in a dummy that was knocked off.
	local function pay(entry: Entry, now: number)
		local last = entry.last
		if last == nil then
			return
		end
		for userId, coins in LobbyActivityRules.dummyReward(entry.rare, last, entry.hits, now) do
			local player = Players:GetPlayerByUserId(userId)
			local paid = if player ~= nil then options.data.payLobby(player, coins) else nil
			if player == nil or paid == nil then
				continue
			end
			if paid.coins > 0 then
				local kind = if not entry.rare
					then "LobbyDummyKnockOff"
					elseif userId == last then "GoldenDummyFinisher"
					else "GoldenDummyAssist"
				Net.lobbyReward:fire(player, if entry.rare then "GOLDEN DUMMY!" else "DUMMY KNOCK-OFF!", paid.coins)
				options.onReward(player, kind, paid.coins, paid.balance)
			else
				Net.lobbyReward:fire(player, "Daily lobby coin limit reached", 0)
			end
			options.onDefeat(player, entry.rare, userId == last)
			Log.info("Lobby", `{player.Name} earned {paid.coins} coins for {entry.body.Name}`)
		end
	end

	-- Takes a dummy away (after its splash, if it fell), and pays for it if it was knocked off.
	local function remove(slot: number, entry: Entry, now: number, knockedOff: boolean)
		-- Taken off the list first, so nothing can hit it or pay for it twice.
		entries[slot] = nil
		byBody[entry.body] = nil
		nextAt[slot] = if entry.rare then nextRare(now) else now + tuning.roamingRespawnSeconds
		entry.moves.stop()
		if not knockedOff then
			entry.body:Destroy()
			return
		end
		task.delay(SINK_SECONDS, function()
			entry.body:Destroy()
		end)
		pay(entry, now)
	end

	-- Whether a dummy is in the water, or on the arena.
	local function isKnockedOff(root: BasePart, humanoid: Humanoid): boolean
		local feet = WaterRules.feetHeight(root.Position.Y, root.Size.Y, AvatarGeometry.hipHeight(humanoid))
		if WaterRules.touches(feet, options.waterTop) then
			return true
		end
		local apart = (root.Position - Config.arena.center) * Vector3.new(1, 0, 1)
		return apart.Magnitude < Config.arena.across / 2 + ARENA_MARGIN
	end

	local function look()
		local now = os.clock()
		local players = playersHere()
		for slot, entry in entries do
			local humanoid, root = Bodies.living(entry.body)
			if humanoid == nil or root == nil or now >= entry.leavesAt then
				remove(slot, entry, now, false)
			elseif isKnockedOff(root, humanoid) then
				remove(slot, entry, now, true)
			elseif options.isDown(entry.body) then
				-- Somebody punched it away: the others keep clear of where it is now, and it does not go on to where it
				-- was going.
				entry.spot = root.Position
				entry.moves.rest(root.Position)
			elseif #players > 0 and now >= entry.nextHopAt then
				-- (With nobody in the lobby to see it, they stand still.)
				local spot = openSpot(slot, players, 0, root.Position)
				if spot ~= nil then
					entry.nextHopAt = now + tuning.roamingHopSeconds * random:NextNumber(0.85, 1.15)
					entry.spot = spot
					entry.moves.hop(spot)
				end
			end
		end
		if #players == 0 then
			return
		end
		-- At most one new one at a time: making them takes a moment.
		for slot = 1, rareSlot do
			if entries[slot] == nil and now >= (nextAt[slot] or 0) then
				add(slot, players)
				return
			end
		end
	end

	Safely.loop("Lobby", tuning.lobbyCheckSeconds, look)

	local function canHit(attackerId: number, body: Model): boolean
		local player = Players:GetPlayerByUserId(attackerId)
		return byBody[body] ~= nil and player ~= nil and options.isLobbyPlayer(player)
	end

	return {
		owns = function(body: Model): boolean
			return byBody[body] ~= nil
		end,
		canHit = canHit,
		recordHit = function(attackerId: number, body: Model)
			local entry = byBody[body]
			if entry ~= nil then
				entry.hits[attackerId] = os.clock()
				entry.last = attackerId
			end
		end,
		callGolden = function()
			nextAt[rareSlot] = 0
		end,
	}
end

return LobbyDummies
