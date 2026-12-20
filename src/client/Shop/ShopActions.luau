--!strict

-- Asks the server to buy or equip a cosmetic, or tells it the player looked at a category in the Locker (as in
-- Bombastic). The server decides and answers with what happened, which is all the screen ever knows: it can ask, but
-- only the server can change a player's coins or cosmetics.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Net = require(ReplicatedStorage.Shared.Net)

local ShopActions = {}

-- Waits for the answer (see Net.buyItem). A failure to reach the server counts as "Failed".
function ShopActions.buy(id: string): string
	local ok, result = Net.buyItem:request(id):await()
	return if ok then result else "Failed"
end

-- Waits for the answer (see Net.equipItem). "" empties the comic text or title slot.
function ShopActions.equip(category: Catalogue.Category, id: string): string
	local ok, result = Net.equipItem:request(category, id):await()
	return if ok then result else "Failed"
end

function ShopActions.markSeen(category: Catalogue.Category)
	Net.markSeen:fire(category)
end

return ShopActions
