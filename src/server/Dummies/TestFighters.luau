--!strict

-- Test fighters: dummies that join every match in Studio, so one person testing alone can start a match, fight it and
-- win it. They stand still on their start spots and never punch. They exist only in Studio (Config.dev.testFighters),
-- never in a live game, where there are no bots.
local Dummy = require(script.Parent.Dummy)

local TestFighters = {}

-- Their ids count down from here. A real player's id is never below 1, and the players that Studio simulates in a test
-- with several players have -1, -2 and so on: with the same ids, such a player and a test fighter would be one fighter.
local FIRST_ID = -1001

-- Grey, so nobody takes them for players.
local LOOK: Dummy.Look = {
	displayName = "",
	skin = Color3.fromRGB(200, 200, 200),
	shirt = Color3.fromRGB(120, 120, 130),
	pants = Color3.fromRGB(80, 80, 90),
}

export type TestFighters = {
	ids: () -> { number },
	isTestFighter: (userId: number) -> boolean,
	nameOf: (userId: number) -> string,
	-- Its body right now, if it has one. It only has one during a match.
	characterOf: (userId: number) -> Model?,
	-- Puts a fresh body for this test fighter in the world, where `place` says. Yields while it is built.
	spawn: (userId: number, place: (hipHeight: number, rootHeight: number) -> CFrame) -> Model,
	-- Takes its body away.
	remove: (userId: number) -> (),
	removeAll: () -> (),
}

function TestFighters.new(count: number): TestFighters
	local ids: { number } = {}
	for index = 1, count do
		table.insert(ids, FIRST_ID - index + 1)
	end
	local bodies: { [number]: Model } = {}

	local self = {} :: TestFighters

	function self.ids(): { number }
		return table.clone(ids)
	end

	function self.isTestFighter(userId: number): boolean
		return table.find(ids, userId) ~= nil
	end

	function self.nameOf(userId: number): string
		return `Test Fighter {FIRST_ID - userId + 1}`
	end

	function self.characterOf(userId: number): Model?
		local body: Model? = bodies[userId]
		return if body ~= nil and body.Parent ~= nil then body else nil
	end

	function self.spawn(userId: number, place: (hipHeight: number, rootHeight: number) -> CFrame): Model
		self.remove(userId)
		local look = table.clone(LOOK)
		look.displayName = self.nameOf(userId)
		local body = Dummy.build({
			look = look,
			name = self.nameOf(userId),
			bodyId = tostring(userId),
			place = place,
		})
		bodies[userId] = body
		return body
	end

	function self.remove(userId: number)
		local body: Model? = bodies[userId]
		bodies[userId] = nil
		if body ~= nil then
			body:Destroy()
		end
	end

	function self.removeAll()
		for _, userId in ids do
			self.remove(userId)
		end
	end

	return self
end

return TestFighters
