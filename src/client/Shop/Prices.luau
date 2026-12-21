--!strict

-- The Robux price of each offer, as Roblox has it (stage 10). The screens show what Roblox will ask, so the price on a
-- button always matches the purchase prompt, also after the owner changes a price on the website or for a player who
-- gets a discount. Roblox is asked about an offer the first time a screen shows its price, and the answer is kept for
-- the rest of the visit.
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Log = require(ReplicatedStorage.Shared.Log)
local Offers = require(ReplicatedStorage.Shared.Game.Offers)
local Vide = require(ReplicatedStorage.Packages.Vide)

local source = Vide.source

local Prices = {}

-- Every price asked for so far, by kind and id.
local known: { [string]: Vide.Source<Offers.Price> } = {}

-- Asks Roblox, a few times if it fails for a moment.
local function ask(kind: Offers.Kind, id: number): Offers.Price
	local infoType = if kind == "Pass" then Enum.InfoType.GamePass else Enum.InfoType.Product
	local tries = Config.robux.askTries
	local problem: any = nil
	for try = 1, tries do
		local ok, info = pcall(function(): any
			return MarketplaceService:GetProductInfoAsync(id, infoType)
		end)
		if ok then
			return Offers.priceFrom(info)
		end
		problem = info
		if try < tries then
			task.wait(Config.robux.askRetrySeconds)
		end
	end
	Log.warn("Shop", `Could not get the price of {kind} {id}: {problem}`)
	return "Unknown"
end

-- The price of the offer with this developer product or game pass id: "Soon" while the id is 0, and "Asking" until
-- Roblox answers. Read inside Vide (a screen's property or a derive), it updates once Roblox has answered.
function Prices.of(kind: Offers.Kind, id: number): Offers.Price
	if not Offers.forSale(id) then
		return "Soon"
	end
	local key = `{kind}:{id}`
	local price = known[key]
	if price == nil then
		-- (Typed by hand: the type checker would widen "Asking" to any string.)
		local asked = source("Asking" :: any) :: Vide.Source<Offers.Price>
		known[key] = asked
		-- Asked after the screen has finished drawing, so the answer never arrives while Vide is still working.
		task.defer(function()
			asked(ask(kind, id))
		end)
		price = asked
	end
	return price()
end

return Prices
