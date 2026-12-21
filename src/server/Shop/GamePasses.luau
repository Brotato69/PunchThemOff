--!strict

-- Gives players the Robux-only cosmetics whose game passes they bought (stage 10, adapted from Bombastic's PetPass):
-- when they buy one, and every time they join, so a pass bought on the Roblox website, in another server, or before
-- their data could be saved is never lost. A game pass is bought once and Roblox remembers who bought it. The cosmetic
-- is the player's for good, so only a real purchase gives it, never one of Roblox's free trials (a trial lasts one
-- visit). A cosmetic the player just bought is put on at once (as in the coin shop), unless they are in a match.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Config = require(ReplicatedStorage.Shared.Config)
local Log = require(ReplicatedStorage.Shared.Log)
local Net = require(ReplicatedStorage.Shared.Net)
local Offers = require(ReplicatedStorage.Shared.Game.Offers)
local RewardNotes = require(ReplicatedStorage.Shared.Game.RewardNotes)
local Trove = require(ReplicatedStorage.Packages.Trove)
local DevHooks = require(script.Parent.Parent.DevHooks)
local PlayerDataApi = require(script.Parent.Parent.Data.PlayerDataApi)

export type Deps = {
	data: PlayerDataApi.PlayerData,
	-- Puts an item the player owns on them, for every screen to see (CosmeticsService).
	wear: (player: Player, category: Catalogue.Category, id: string) -> (),
	-- Whether the player is in the running match and still standing (nothing is put on them then).
	inMatch: (userId: number) -> boolean,
	-- Asks Roblox whether the player bought a game pass (a test gives a stand-in). Roblox's answer by default.
	owns: ((player: Player, passId: number) -> boolean)?,
	-- The offers and their ids (Config.robux unless a test gives its own).
	settings: Config.RobuxSettings?,
}

local GamePasses = {}

-- Asks Roblox whether the player bought the game pass `passId`. A free trial does not count (Roblox's "Owned", not
-- "Active"). Roblox can be slow or fail for a moment, so it is asked a few times; if it still cannot be found out, the
-- answer is false and their next visit asks again.
function GamePasses.owns(player: Player, passId: number): boolean
	local tries = Config.robux.askTries
	local problem: any = nil
	for try = 1, tries do
		local ok, ownership = pcall(function(): { [string]: any }
			return MarketplaceService:GetPassOwnershipAsync(player, passId)
		end)
		if ok then
			return type(ownership) == "table" and ownership.Owned == true
		end
		problem = ownership
		if try < tries then
			task.wait(Config.robux.askRetrySeconds)
			if player.Parent ~= Players then
				return false
			end
		end
	end
	Log.warn("Shop", `Could not find out whether {player.Name} owns game pass {passId}: {problem}`)
	return false
end

-- Gives the player every exclusive cosmetic whose game pass they own and do not have yet. Returns the ones given.
function GamePasses.check(deps: Deps, player: Player): { string }
	local owns: (Player, number) -> boolean = deps.owns or GamePasses.owns
	local settings = deps.settings or Config.robux
	local given: { string } = {}
	for _, exclusive in settings.exclusives do
		if Offers.forSale(exclusive.passId) and owns(player, exclusive.passId) then
			if deps.data.grantExclusive(player, exclusive.item) == true then
				table.insert(given, exclusive.item)
			end
		end
	end
	return given
end

-- The player just bought the exclusive cosmetic `item`: it is theirs, and on them unless they are in a match.
-- Returns whether it is new to them.
function GamePasses.bought(deps: Deps, player: Player, item: string): boolean
	local new = deps.data.grantExclusive(player, item) == true
	local found = Catalogue.item(item)
	if found ~= nil and not deps.inMatch(player.UserId) then
		deps.wear(player, found.category, item)
	end
	return new
end

-- Roblox closed a game pass's purchase prompt (`wasPurchased` also says true when the player started a free trial).
-- Returns the exclusive cosmetic to give for good, once Roblox confirms the pass was bought, or nil.
function GamePasses.finished(deps: Deps, player: Player, passId: number, wasPurchased: boolean): string?
	local item = if wasPurchased then Offers.exclusiveForPass(passId, deps.settings) else nil
	if item == nil then
		return nil
	end
	local owns: (Player, number) -> boolean = deps.owns or GamePasses.owns
	if not owns(player, passId) then
		Log.info("Shop", `{player.Name} has the game pass of {item} without buying it (a free trial): not given`)
		return nil
	end
	return item
end

-- Starts giving exclusive cosmetics to the players who bought their game passes. Returns a function that stops it.
function GamePasses.start(deps: Deps): () -> ()
	local trove = Trove.new()

	local function arrived(player: Player)
		if not deps.data.waitUntilLoaded(player) then
			return
		end
		local given = GamePasses.check(deps, player)
		local notes = {}
		for _, item in given do
			table.insert(notes, RewardNotes.boughtItem(item))
		end
		if #notes > 0 and player.Parent == Players then
			Net.rewards:fire(player, notes)
		end
	end
	trove:Connect(Players.PlayerAdded, function(player: Player)
		task.spawn(arrived, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(arrived, player)
	end

	local function boughtNow(player: Player, item: string): boolean
		local new = GamePasses.bought(deps, player, item)
		Log.info("Shop", `{player.Name} bought the game pass of {item}`)
		if new then
			Net.rewards:fire(player, { RewardNotes.boughtItem(item) })
		end
		return new
	end

	-- A game pass's purchase prompt closed. This comes from Roblox itself, on the server, not from the player's screen;
	-- the purchase is still checked with Roblox, because starting a free trial says "purchased" too.
	trove:Connect(
		MarketplaceService.PromptGamePassPurchaseFinished,
		function(player: Player, passId: number, wasPurchased: boolean)
			local item = GamePasses.finished(deps, player, passId, wasPurchased)
			if item ~= nil and player.Parent == Players then
				boughtNow(player, item)
			end
		end
	)

	-- Studio only: as if the player bought the game pass of the exclusive cosmetic `item`, whether or not the pass is
	-- made on Roblox yet. Returns whether the item was new to them, or nil if it is not an exclusive.
	DevHooks.add("BuyPass", function(player: Player, item: string): boolean?
		if Offers.exclusive(item, deps.settings) == nil then
			return nil
		end
		return boughtNow(player, item)
	end)

	return function()
		trove:Destroy()
	end
end

return GamePasses
