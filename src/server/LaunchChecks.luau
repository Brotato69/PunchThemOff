--!strict

-- What is still left to do before the game goes live: the Battle Pass dates, the Robux offers and how many players a
-- server takes (asked for by the outside review of 23 Dec 2026, PTO-10). In Studio the Output window shows the list at
-- the start of every playtest. It only tells the owner: nothing here changes a setting or stops the game. Plain lookups,
-- so every rule can be tested.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Offers = require(ReplicatedStorage.Shared.Game.Offers)
local Seasons = require(ReplicatedStorage.Shared.Game.Seasons)

export type Facts = {
	-- The moment to look at, in seconds since 1970 (os.time()).
	at: number,
	-- How many players one server takes (Players.MaxPlayers), and one match (Config.match.maxPlayers).
	serverSize: number,
	matchSize: number,
	-- The Robux offers (Config.robux).
	robux: Config.RobuxSettings,
}

local DAY_SECONDS = 24 * 60 * 60
-- A first season that began longer ago than this, in days, did not begin with the launch.
local LAUNCH_WEEK_DAYS = 7
-- The rewards of the next season should be there this long before it starts, in days.
local NEXT_SEASON_DAYS = 14

local LaunchChecks = {}

local function dateOf(unixTime: number): string
	return DateTime.fromUnixTimestamp(unixTime):FormatUniversalTime("D MMM YYYY", "en-us")
end

local function checkSeasons(at: number, list: { string })
	local number = Seasons.numberAt(at)
	if number < 1 then
		table.insert(
			list,
			`Go live on or after {dateOf(Seasons.startsAt(1))}: the Battle Pass starts then, and players have none before it.`
		)
		return
	end
	if Seasons.get(number) == nil then
		table.insert(
			list,
			`Season {number} of the Battle Pass is running without rewards: add them in Game/Seasons.luau.`
		)
		return
	end
	if number == 1 and at - Seasons.startsAt(1) >= LAUNCH_WEEK_DAYS * DAY_SECONDS then
		table.insert(
			list,
			`Set Config.pass.firstSeason to the launch Monday: season 1 of the Battle Pass began on {dateOf(
				Seasons.startsAt(1)
			)}.`
		)
	end
	local endsAt = Seasons.endsAt(number)
	if Seasons.get(number + 1) == nil and endsAt - at <= NEXT_SEASON_DAYS * DAY_SECONDS then
		table.insert(
			list,
			`Season {number} of the Battle Pass ends on {dateOf(endsAt)}: add season {number + 1} in Game/Seasons.luau.`
		)
	end
end

local function checkOffers(robux: Config.RobuxSettings, season: number, list: { string })
	local missing: { string } = {}
	-- Products and game passes each have their own ids.
	local products: { [number]: string } = {}
	local passes: { [number]: string } = {}
	local function check(name: string, id: number, taken: { [number]: string })
		if id == 0 then
			table.insert(missing, name)
		elseif not Offers.forSale(id) or id % 1 ~= 0 then
			table.insert(list, `The id of the Robux offer {name} cannot be right: {id}.`)
		elseif taken[id] ~= nil then
			table.insert(list, `The Robux offers {taken[id]} and {name} have the same id: {id}.`)
		else
			taken[id] = name
		end
	end
	for _, bundle in robux.coinBundles do
		check(bundle.id, bundle.productId, products)
	end
	check("boost", robux.boost.productId, products)
	for number, id in robux.premium.products do
		-- Only the running season's pass has to be for sale.
		if id ~= 0 or number == season then
			check(`premium_{number}`, id, products)
		end
	end
	if robux.premium.products[season] == nil and Seasons.get(season) ~= nil then
		table.insert(missing, `premium_{season}`)
	end
	for _, exclusive in robux.exclusives do
		check(exclusive.item, exclusive.passId, passes)
	end
	if #missing > 0 then
		table.insert(
			list,
			`{#missing} Robux offers have no id yet, so the shop says "coming soon" (docs/robux-setup.md): {table.concat(
				missing,
				", "
			)}.`
		)
	end
end

-- Everything that is left to do, each as one sentence. An empty list: nothing.
function LaunchChecks.toDo(facts: Facts): { string }
	local list: { string } = {}
	checkSeasons(facts.at, list)
	checkOffers(facts.robux, math.max(Seasons.numberAt(facts.at), 1), list)
	if facts.serverSize > facts.matchSize then
		table.insert(
			list,
			`Set the server size on Roblox to {facts.matchSize} players: it is {facts.serverSize}, but a match takes {facts.matchSize}, and whoever joined last would never get a place.`
		)
	end
	return list
end

return LaunchChecks
