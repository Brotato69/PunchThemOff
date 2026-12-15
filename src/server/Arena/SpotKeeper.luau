--!strict

-- Hands out start spots so no two players stand on the same one, spread out as far as possible: the second player
-- stands opposite the first, then the gaps are filled in between.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaLayout = require(ReplicatedStorage.Shared.Game.ArenaLayout)

local SpotKeeper = {}

export type SpotKeeper = {
	-- A free spot for this player (the one they already hold, if any), or nil when every spot is taken.
	take: (userId: number) -> number?,
	-- Frees the player's spot.
	release: (userId: number) -> (),
}

-- The order spots are handed out in: 1 and the one opposite, then the ones between, and so on.
function SpotKeeper.preferenceOrder(spotCount: number): { number }
	local order: { number } = {}
	local seen: { [number]: boolean } = {}
	local count = 1
	while #order < spotCount and count <= spotCount do
		for _, index in ArenaLayout.spotsFor(count, spotCount) do
			if not seen[index] then
				seen[index] = true
				table.insert(order, index)
			end
		end
		count *= 2
	end
	for index = 1, spotCount do
		if not seen[index] then
			table.insert(order, index)
		end
	end
	return order
end

function SpotKeeper.new(spotCount: number): SpotKeeper
	local order = SpotKeeper.preferenceOrder(spotCount)
	local holderOf: { [number]: number } = {}
	local spotOf: { [number]: number } = {}

	return {
		take = function(userId: number): number?
			local held = spotOf[userId]
			if held ~= nil then
				return held
			end
			for _, index in order do
				if holderOf[index] == nil then
					holderOf[index] = userId
					spotOf[userId] = index
					return index
				end
			end
			return nil
		end,
		release = function(userId: number)
			local held = spotOf[userId]
			if held ~= nil then
				holderOf[held] = nil
				spotOf[userId] = nil
			end
		end,
	}
end

return SpotKeeper
