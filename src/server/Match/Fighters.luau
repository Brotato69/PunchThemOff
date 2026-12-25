--!strict

-- Everyone who can be in a match: the real players, and (in Studio only) the test fighters (adapted from Bombastic's
-- Fighters). The rest of the server asks here for a fighter's character or name by their id, so it never needs to care
-- which kind they are.
local Players = game:GetService("Players")

local TestFighters = require(script.Parent.Parent.Dummies.TestFighters)

export type Entry = {
	userId: number,
	name: string,
	-- The character, if the fighter has one right now. A test fighter only has one during a match.
	character: Model?,
	-- Whether the player is ready to play: their device has loaded the game, and their saved data is here. Test
	-- fighters always are.
	arrived: boolean,
	isTestFighter: boolean,
}

export type Fighters = {
	-- Everyone in the server who could fight, real players first, then the test fighters.
	everyone: () -> { Entry },
	characterOf: (userId: number) -> Model?,
	nameOf: (userId: number) -> string?,
	-- Whose character this is, whether the fighter is a real player or a test fighter.
	userIdOfCharacter: (instance: Instance) -> number?,
	isTestFighter: (userId: number) -> boolean,
}

local FightersModule = {}

-- `hasArrived` says whether a player is ready to play (see Entry.arrived). `testFighters` is nil outside Studio.
function FightersModule.new(hasArrived: (player: Player) -> boolean, testFighters: TestFighters.TestFighters?): Fighters
	local self = {} :: Fighters

	function self.everyone(): { Entry }
		local list: { Entry } = {}
		for _, player in Players:GetPlayers() do
			table.insert(list, {
				userId = player.UserId,
				name = player.DisplayName,
				character = player.Character,
				arrived = hasArrived(player),
				isTestFighter = false,
			})
		end
		if testFighters ~= nil then
			for _, userId in testFighters.ids() do
				table.insert(list, {
					userId = userId,
					name = testFighters.nameOf(userId),
					character = testFighters.characterOf(userId),
					arrived = true,
					isTestFighter = true,
				})
			end
		end
		return list
	end

	function self.characterOf(userId: number): Model?
		local player = Players:GetPlayerByUserId(userId)
		if player ~= nil then
			return player.Character
		end
		return if testFighters ~= nil then testFighters.characterOf(userId) else nil
	end

	function self.nameOf(userId: number): string?
		local player = Players:GetPlayerByUserId(userId)
		if player ~= nil then
			return player.DisplayName
		end
		if testFighters ~= nil and testFighters.isTestFighter(userId) then
			return testFighters.nameOf(userId)
		end
		return nil
	end

	function self.userIdOfCharacter(instance: Instance): number?
		local player = Players:GetPlayerFromCharacter(instance)
		if player ~= nil then
			return player.UserId
		end
		if testFighters ~= nil then
			for _, userId in testFighters.ids() do
				if testFighters.characterOf(userId) == instance then
					return userId
				end
			end
		end
		return nil
	end

	function self.isTestFighter(userId: number): boolean
		return testFighters ~= nil and testFighters.isTestFighter(userId)
	end

	return self
end

return FightersModule
