--!strict

-- Asks the server to buy or equip a cosmetic, or tells it the player looked at a category in the Locker (as in
-- Bombastic), and opens Roblox's purchase prompt for a Robux offer. The server decides and answers with what happened,
-- which is all the screen ever knows: it can ask, but only the server can change a player's coins or cosmetics.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Log = require(ReplicatedStorage.Shared.Log)
local Net = require(ReplicatedStorage.Shared.Net)
local Offers = require(ReplicatedStorage.Shared.Game.Offers)

-- How long after opening a purchase prompt another press opens none, in seconds (a double tap opens one prompt).
local PROMPT_GAP_SECONDS = 1

local ShopActions = {}

local lastPrompt = -math.huge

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

-- Opens Roblox's purchase prompt for a Robux offer: a developer product (a coin bundle, the boost or a premium pass) or
-- a game pass (an exclusive). The player confirms in Roblox's prompt, and the server pays what they bought (see
-- Receipts and GamePasses); the screen only opens the prompt. Returns false when the offer cannot be bought yet (its
-- id is 0).
function ShopActions.buyWithRobux(kind: Offers.Kind, id: number): boolean
	if not Offers.forSale(id) then
		return false
	end
	local now = os.clock()
	if now - lastPrompt < PROMPT_GAP_SECONDS then
		return true
	end
	lastPrompt = now
	local ok, problem = pcall(function()
		if kind == "Pass" then
			MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, id)
		else
			MarketplaceService:PromptProductPurchase(Players.LocalPlayer, id)
		end
	end)
	if not ok then
		Log.warn("Shop", `Could not open the purchase prompt of {kind} {id}: {problem}`)
	end
	return true
end

return ShopActions
