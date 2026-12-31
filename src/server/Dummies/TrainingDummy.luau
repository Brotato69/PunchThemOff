--!strict

-- The tutorial: every new player gets a training dummy of their own on the right side of the lobby, with the water
-- behind it. Three punches (Config.lobbyActivities.tutorialHits) send it flying: the first ones only knock it back a
-- little and raise its damage, the last one throws it like any punch at that damage. A sign beside it counts along.
-- Knocking it off pays the tutorial's coins, once ever. Nobody else can hit it, and it never holds a player back: a
-- match takes them along whenever it starts, and a fresh dummy waits for them in the lobby after it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AvatarGeometry = require(ReplicatedStorage.Shared.Game.AvatarGeometry)
local Bodies = require(ReplicatedStorage.Shared.Game.Bodies)
local Config = require(ReplicatedStorage.Shared.Config)
local Damages = require(ReplicatedStorage.Shared.Game.Damages)
local LobbyActivityRules = require(ReplicatedStorage.Shared.Game.LobbyActivityRules)
local Log = require(ReplicatedStorage.Shared.Log)
local Net = require(ReplicatedStorage.Shared.Net)
local Phase = require(ReplicatedStorage.Shared.Game.Phase)
local Safely = require(ReplicatedStorage.Shared.Safely)
local PlayerDataApi = require(script.Parent.Parent.Data.PlayerDataApi)
local LobbyArt = require(script.Parent.Parent.Lobby.LobbyArt)
local MatchListener = require(script.Parent.Parent.Match.MatchListener)
local Dummy = require(script.Parent.Dummy)

export type Options = {
	data: PlayerDataApi.PlayerData,
	-- Whether a player is in the lobby (alive, not in the match), with their data loaded.
	isLobbyPlayer: (player: Player) -> boolean,
	-- Sets the damage kept under a body's id.
	setDamage: (bodyId: string, damage: number) -> (),
	-- Hits a body like any punch does: adds its damage and throws it. Nil if that did not work.
	knock: (body: Model, direction: Vector3) -> number?,
	-- A player knocked off their dummy for the first time (for the analytics).
	onDone: (player: Player) -> (),
}

export type Tutorial = {
	-- Gives a player who has a new character in the lobby their dummy, if they still need one, and puts them in front of
	-- it. Waits until their data has loaded.
	prepare: (player: Player, character: Model) -> (),
	-- Whether this body is one of the tutorial's dummies.
	owns: (body: Model) -> boolean,
	-- Whether a punch by the player with this id would count on this dummy right now.
	canHit: (attackerId: number, body: Model) -> boolean,
	-- That player's punch hit it. Returns the dummy's damage after it, or nil if the punch did not count.
	hit: (attackerId: number, body: Model) -> number?,
	-- Takes the dummies of players who are put into a match away.
	listener: MatchListener.Listener,
}

-- One player's place: their dummy, where it stands, and how many punches it took.
type Station = {
	player: Player,
	body: Model,
	bodyId: string,
	place: number,
	frame: CFrame,
	-- The way the dummy flies: away from the player, over the water.
	outward: Vector3,
	-- The sign that counts along (nil if it could not be made).
	sign: LobbyArt.CounterSign?,
	hits: number,
	-- From when (os.clock()) the next punch counts: once the dummy stands still again.
	readyAt: number,
}

local LOOK: Dummy.Look = {
	displayName = "Your training dummy",
	skin = LobbyArt.DUMMY_SKIN,
	shirt = LobbyArt.DUMMY_SHIRT,
	pants = LobbyArt.DUMMY_SKIN,
}

local TrainingDummy = {}

-- Puts a player in front of a place, facing its dummy.
local function stand(character: Model, humanoid: Humanoid, root: BasePart, floor: CFrame)
	character:PivotTo(floor + Vector3.yAxis * (AvatarGeometry.legHeight(root, humanoid) + 0.1))
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
end

function TrainingDummy.start(options: Options): Tutorial
	local tuning = Config.lobbyActivities
	local stations: { [Player]: Station } = {}
	local byBody: { [Model]: Station } = {}
	-- Who has which place (also while their dummy is still being made).
	local taken: { [number]: Player } = {}

	local function free(player: Player)
		for place, owner in taken do
			if owner == player then
				taken[place] = nil
			end
		end
	end

	local function remove(player: Player)
		local station = stations[player]
		if station ~= nil then
			stations[player] = nil
			byBody[station.body] = nil
			options.setDamage(station.bodyId, 0)
			station.body:Destroy()
			if station.sign ~= nil then
				station.sign.model:Destroy()
			end
			player:SetAttribute(LobbyActivityRules.TUTORIAL_ATTRIBUTE, nil)
		end
		free(player)
	end

	local function prepare(player: Player, character: Model)
		if not options.data.waitUntilLoaded(player) then
			return
		end
		remove(player)
		local function isWaiting(): boolean
			return player.Character == character
				and options.data.tutorialDone(player) == false
				and options.isLobbyPlayer(player)
		end
		if not isWaiting() then
			return
		end
		local place = LobbyActivityRules.tutorialPlace(function(candidate: number): boolean
			local owner: Player? = taken[candidate]
			return owner == nil
		end)
		if place == nil then
			-- Every place is taken (there are as many as a full server has players): the tutorial waits until they come
			-- back from a match.
			return
		end
		taken[place] = player
		local playerFrame, dummyFrame = LobbyActivityRules.tutorialFrames(place)
		local bodyId = LobbyActivityRules.trainingDummyId(player.UserId)

		local body: Model? = nil
		Safely.run("Tutorial", function()
			body = Dummy.build({
				look = LOOK,
				name = `TrainingDummy_{player.UserId}`,
				bodyId = bodyId,
				place = function(hipHeight: number, rootHeight: number): CFrame
					return dummyFrame + Vector3.yAxis * (hipHeight + rootHeight / 2)
				end,
			})
		end)
		local built = body
		if built ~= nil then
			built:SetAttribute(Damages.HIDES_ZERO_ATTRIBUTE, true)
			Safely.run("LobbyArt", function()
				LobbyArt.dressDummy(built, false)
			end)
			Dummy.keepWithServer(built)
		end
		-- Making a dummy takes a moment: a match may have taken the player, or they left or got another character.
		local _, dummyRoot = Bodies.living(built)
		local humanoid, root = Bodies.living(character)
		if
			built == nil
			or dummyRoot == nil
			or humanoid == nil
			or root == nil
			or taken[place] ~= player
			or not isWaiting()
		then
			if built ~= nil then
				built:Destroy()
			end
			if taken[place] == player then
				taken[place] = nil
			end
			return
		end

		-- It stands still until the last punch.
		dummyRoot.Anchored = true
		local sign: LobbyArt.CounterSign? = nil
		Safely.run("LobbyArt", function()
			local made = LobbyArt.counterSign(dummyFrame, tuning.tutorialHits)
			made.model.Parent = workspace
			sign = made
		end)
		local station: Station = {
			player = player,
			body = built,
			bodyId = bodyId,
			place = place,
			frame = built:GetPivot(),
			outward = playerFrame.LookVector,
			sign = sign,
			hits = 0,
			readyAt = 0,
		}
		stations[player] = station
		byBody[built] = station
		options.setDamage(bodyId, 0)
		stand(character, humanoid, root, playerFrame)
		player:SetAttribute(LobbyActivityRules.TUTORIAL_ATTRIBUTE, 0)
		Log.debug("Tutorial", `{player.Name} has a training dummy at place {place}`)
	end

	local function canHit(attackerId: number, body: Model): boolean
		local station = byBody[body]
		return station ~= nil
			and station.player.UserId == attackerId
			and station.hits < tuning.tutorialHits
			and os.clock() >= station.readyAt
			and options.isLobbyPlayer(station.player)
	end

	local function count(station: Station)
		station.hits += 1
		if station.sign ~= nil then
			station.sign.show(station.hits)
		end
		station.player:SetAttribute(LobbyActivityRules.TUTORIAL_ATTRIBUTE, station.hits)
	end

	-- A punch before the last one: more damage, and the dummy swings back a little.
	local function recoil(station: Station): number
		count(station)
		station.readyAt = os.clock() + tuning.tutorialResetSeconds
		local damage = station.hits * Config.damage.perPunch
		options.setDamage(station.bodyId, damage)
		station.body:PivotTo(station.frame + station.outward * tuning.tutorialRecoil)
		task.delay(tuning.tutorialResetSeconds, function()
			if byBody[station.body] == station and station.hits < tuning.tutorialHits then
				station.body:PivotTo(station.frame)
			end
		end)
		return damage
	end

	-- The last punch: the dummy is let go, and thrown like any other body.
	local function knockOff(station: Station): number?
		local _, root = Bodies.living(station.body)
		if root == nil then
			return nil
		end
		station.body:PivotTo(station.frame)
		root.Anchored = false
		local damage = options.knock(station.body, station.outward)
		if damage == nil then
			root.Anchored = true
			return nil
		end
		count(station)
		local player = station.player
		if options.data.finishTutorial(player) then
			Net.lobbyReward:fire(player, "FIRST KNOCK-OFF!", tuning.tutorialCoins)
			options.onDone(player)
		end
		task.delay(tuning.tutorialFinishSeconds, function()
			if stations[player] == station then
				remove(player)
			end
		end)
		return damage
	end

	Players.PlayerRemoving:Connect(remove)

	return {
		prepare = prepare,
		owns = function(body: Model): boolean
			return byBody[body] ~= nil
		end,
		canHit = canHit,
		hit = function(attackerId: number, body: Model): number?
			local station = byBody[body]
			if station == nil or not canHit(attackerId, body) then
				return nil
			end
			return if station.hits + 1 < tuning.tutorialHits then recoil(station) else knockOff(station)
		end,
		listener = {
			onStateChanged = function(state, previous)
				if state.phase ~= Phase.Intro or previous.phase == Phase.Intro then
					return
				end
				for _, userId in state.fighters do
					local player = Players:GetPlayerByUserId(userId)
					if player ~= nil then
						remove(player)
					end
				end
			end,
		},
	}
end

return TrainingDummy
