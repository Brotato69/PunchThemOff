--!strict

-- Tests who gets paid for a match, and that something going wrong with one fighter never costs another one their coins.
-- (How much a match pays is tested in Payout.spec, and what it changes in a player's data in PlayerProfile.spec.)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JestGlobals = require(ReplicatedStorage.DevPackages.JestGlobals)
local MatchMachine = require(ReplicatedStorage.Shared.Game.MatchMachine)
local Payout = require(ReplicatedStorage.Shared.Game.Payout)
local PayoutService = require(script.Parent.PayoutService)

local beforeEach = JestGlobals.beforeEach
local describe = JestGlobals.describe
local expect = JestGlobals.expect
local it = JestGlobals.it

local TIMINGS: MatchMachine.Timings = {
	minPlayers = 2,
	maxPlayers = 8,
	lobbyCountdown = 1,
	introSeconds = 1,
	winnerShownFor = 1,
}

-- Stand-ins for three players and a test fighter.
local ANN, BEN, CAS, DUMMY = 1, 2, 3, -1

local function playerWith(userId: number): Player
	return { UserId = userId, Name = `Player {userId}` } :: any
end

describe("PayoutService", function()
	-- Whose data was changed, in order, who was shown a pop-up, and who the analytics heard about.
	local counted: { number }
	local shown: { number }
	local reported: { number }
	-- The last pop-up each player was shown.
	local cards: { [number]: Payout.Payout }
	-- Who is in the server, whose data is not loaded, and whose data or pop-up breaks.
	local here: { [number]: boolean }
	local noData: { [number]: boolean }
	local brokenData: { [number]: boolean }
	local brokenScreen: { [number]: boolean }
	local service: PayoutService.PayoutService
	local state: MatchMachine.State

	local function go(nextState: MatchMachine.State)
		local previous = state
		state = nextState
		service.onStateChanged(nextState, previous)
	end

	local function tick()
		go(MatchMachine.tick(state, TIMINGS, { ANN, BEN, CAS, DUMMY }))
	end

	-- Everyone stands on the platform, and the fight has started.
	local function startFight()
		tick()
		tick()
		tick()
		expect(state.phase).toBe("Fight")
	end

	local function out(userId: number, at: number)
		go(MatchMachine.playerRemoved(state, userId, "Eliminated", nil, at))
	end

	-- A player leaves the game: their data is still there for a moment, and then they are gone from the match.
	local function leave(userId: number)
		service.leaving(playerWith(userId))
		here[userId] = nil
		go(MatchMachine.playerRemoved(state, userId, "Left", nil, os.clock()))
	end

	beforeEach(function()
		counted, shown, reported, cards = {}, {}, {}, {}
		here = { [ANN] = true, [BEN] = true, [CAS] = true }
		noData, brokenData, brokenScreen = {}, {}, {}
		state = MatchMachine.new()
		local data = {} :: any
		data.matchBonuses = function(player: Player): any
			return if noData[player.UserId] then nil else { firstMatch = false, firstOfDay = false }
		end
		data.boostFactor = function(): number
			return 1
		end
		data.recordMatch = function(player: Player, result: any): any
			if brokenData[player.UserId] then
				error("this player's data is broken")
			end
			table.insert(counted, player.UserId)
			local gains = {
				quests = {},
				questCoins = 0,
				questXp = 0,
				setDone = false,
				season = 0,
				tierBefore = 0,
				tier = 0,
				passRewards = {},
				newTitles = {},
			}
			return { coins = result.coins, xp = result.xp, matchesPlayed = 1, boxes = 0, gains = gains }
		end
		service = PayoutService.new({
			data = data,
			fighters = {
				isTestFighter = function(userId: number): boolean
					return userId < 0
				end,
			} :: any,
			tookPart = function(): boolean
				return true
			end,
			successfulHits = function(userId: number): number
				return if userId == BEN then 6 else 0
			end,
			hasFriend = function(): boolean
				return false
			end,
			report = function(player: Player)
				table.insert(reported, player.UserId)
			end,
			playerOf = function(userId: number): Player?
				return if here[userId] then playerWith(userId) else nil
			end,
			show = function(player: Player, payout: Payout.Payout)
				if brokenScreen[player.UserId] then
					error("this player's screen cannot be reached")
				end
				table.insert(shown, player.UserId)
				cards[player.UserId] = payout
			end,
		})
	end)

	it("pays every player once when the match ends, and never a test fighter", function()
		startFight()
		out(DUMMY, 1)
		out(CAS, 2)
		out(ANN, 3)
		expect(counted).toEqual({})
		tick()
		expect(state.phase).toBe("Winner")
		expect(counted).toEqual({ ANN, BEN, CAS })
		expect(shown).toEqual({ ANN, BEN, CAS })
		expect(reported).toEqual({ ANN, BEN, CAS })
		tick()
		expect(state.phase).toBe("Waiting")
		expect(#counted).toBe(3)
	end)

	it("tells each player how their match went: place, hits and knock-offs", function()
		startFight()
		out(DUMMY, 1)
		out(CAS, 2)
		go(MatchMachine.playerRemoved(state, ANN, "Eliminated", BEN, 3))
		tick()
		expect(cards[BEN].summary).toEqual({ place = 1, secondsAlive = 0, hitCount = 6, knockOffs = 1, drew = false })
		expect(cards[ANN].summary).toEqual({ place = 2, secondsAlive = 0, hitCount = 0, knockOffs = 0, drew = false })
	end)

	it("still pays the others when one player's data breaks", function()
		brokenData[ANN] = true
		startFight()
		out(DUMMY, 1)
		out(CAS, 2)
		out(ANN, 3)
		tick()
		expect(counted).toEqual({ BEN, CAS })
		expect(shown).toEqual({ BEN, CAS })
		expect(reported).toEqual({ BEN, CAS })
	end)

	it("still pays the others when one player's data is not here", function()
		noData[BEN] = true
		startFight()
		out(DUMMY, 1)
		out(CAS, 2)
		out(ANN, 3)
		tick()
		expect(counted).toEqual({ ANN, CAS })
	end)

	it("still pays everyone, and nobody twice, when a pop-up cannot be shown", function()
		brokenScreen[ANN] = true
		startFight()
		out(DUMMY, 1)
		out(CAS, 2)
		out(ANN, 3)
		tick()
		tick()
		expect(counted).toEqual({ ANN, BEN, CAS })
		expect(shown).toEqual({ BEN, CAS })
	end)

	it("pays a player who leaves as they go, and not again when they are back before the end", function()
		startFight()
		out(DUMMY, 1)
		leave(CAS)
		expect(counted).toEqual({ CAS })
		expect(shown).toEqual({})
		here[CAS] = true
		out(ANN, 3)
		tick()
		expect(counted).toEqual({ CAS, ANN, BEN })
	end)

	it("pays everyone again for the next match", function()
		startFight()
		out(DUMMY, 1)
		out(CAS, 2)
		out(ANN, 3)
		tick()
		tick()
		startFight()
		out(DUMMY, 11)
		out(CAS, 12)
		out(ANN, 13)
		tick()
		expect(counted).toEqual({ ANN, BEN, CAS, ANN, BEN, CAS })
	end)
end)
