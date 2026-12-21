--!strict

-- The coin shop and the Locker on the server (stage 8). A player's screen can only ask: to buy an item, to wear one,
-- or to say it looked at a category in the Locker. Every request is checked here against the player's saved data (see
-- Cosmetics), because a screen can ask for anything, including things it has no right to. A bought item is put on
-- straight away (as in Bombastic), so the player sees what they bought.
--
-- What each player wears is put on them as attributes (Cosmetics.ATTRIBUTES), so every screen draws their glove,
-- spring, hit effect, splash, comic text and title. Nothing can be bought or changed while the player is in a match
-- (from the 3-2-1 until they are out), and a screen that asks faster than any real player would is told so (the
-- limits are in Config.shop).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(ReplicatedStorage.Shared.Game.Cosmetics)
local Log = require(ReplicatedStorage.Shared.Log)
local Net = require(ReplicatedStorage.Shared.Net)
local RateLimiter = require(ReplicatedStorage.Shared.Game.RateLimiter)
local Trove = require(ReplicatedStorage.Packages.Trove)
local PlayerDataApi = require(script.Parent.Parent.Data.PlayerDataApi)

-- What the screen is told when the player's data has not loaded (yet).
local NOT_READY = "NotReady"
-- What the screen is told when it asks faster than any real player would.
local TOO_FAST = "TooFast"
-- What the screen is told when the player is in a match, where the Locker and the shop are closed.
local IN_MATCH = "InMatch"

export type Deps = {
	data: PlayerDataApi.PlayerData,
	-- Whether the player is in the running match and still standing (the 3-2-1 and the fight).
	inMatch: (userId: number) -> boolean,
	-- The player bought an item (its id); `balance` is their coins after it.
	onBought: (player: Player, itemId: string, price: number, balance: number) -> (),
}

export type CosmeticsService = {
	-- Puts an item the player owns on them (or empties a slot with ""), for every screen to see. Returns the answer for
	-- their screen (see Cosmetics.equip, or NotReady).
	wear: (player: Player, category: Catalogue.Category, id: string) -> string,
	stop: () -> (),
}

local CosmeticsService = {}

local function nameOf(id: string): string
	local item = Catalogue.item(id)
	return if id == "" then "nothing" elseif item ~= nil then item.name else id
end

-- Starts answering requests.
function CosmeticsService.start(deps: Deps): CosmeticsService
	local trove = Trove.new()
	local limiter = RateLimiter.new({
		buy = Config.shop.buyLimit,
		equip = Config.shop.equipLimit,
		seen = Config.shop.seenLimit,
	})

	-- Puts what the player wears on them, for every screen to see.
	local function dress(player: Player)
		local equipped = deps.data.equipped(player)
		if equipped == nil then
			return
		end
		for category: Catalogue.Category, attribute: string in Cosmetics.ATTRIBUTES do
			player:SetAttribute(attribute, equipped[category] or Catalogue.default(category))
		end
	end

	-- Puts an item on the player (or empties a slot with ""). Returns the answer for their screen.
	local function wear(player: Player, category: Catalogue.Category, id: string): string
		local result = deps.data.equip(player, category, id)
		if result == nil then
			return NOT_READY
		end
		if result == "Equipped" and player:GetAttribute(Cosmetics.ATTRIBUTES[category]) ~= id then
			dress(player)
			Log.info("Locker", `{player.Name} wears {nameOf(id)} ({category})`)
		end
		return result
	end

	local function arrived(player: Player)
		if deps.data.waitUntilLoaded(player) then
			dress(player)
		end
	end
	trove:Connect(Players.PlayerAdded, function(player: Player)
		task.spawn(arrived, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(arrived, player)
	end
	trove:Connect(Players.PlayerRemoving, function(player: Player)
		limiter.forget(player.UserId)
	end)

	-- (Remo has already checked that the id is a short string, and the category one of the six.)
	Net.buyItem:onRequest(function(player: Player, id: string): string
		if not limiter.allow(player.UserId, "buy", os.clock()) then
			return TOO_FAST
		end
		if deps.inMatch(player.UserId) then
			return IN_MATCH
		end
		local purchase = deps.data.buy(player, id)
		if purchase == nil then
			return NOT_READY
		end
		local item = Catalogue.item(id)
		if purchase.result == "Bought" and item ~= nil then
			Log.info("Shop", `{player.Name} bought {nameOf(id)} for {purchase.price} coins ({purchase.balance} left)`)
			deps.onBought(player, id, purchase.price, purchase.balance)
			wear(player, item.category, id)
		end
		return purchase.result
	end)

	Net.equipItem:onRequest(function(player: Player, category: Catalogue.Category, id: string): string
		if not limiter.allow(player.UserId, "equip", os.clock()) then
			return TOO_FAST
		end
		if deps.inMatch(player.UserId) then
			return IN_MATCH
		end
		return wear(player, category, id)
	end)

	trove:Add(Net.markSeen:connect(function(player: Player, category: Catalogue.Category)
		if limiter.allow(player.UserId, "seen", os.clock()) then
			deps.data.markSeen(player, category)
		end
	end))

	return {
		wear = wear,
		stop = function()
			trove:Destroy()
		end,
	}
end

return CosmeticsService
