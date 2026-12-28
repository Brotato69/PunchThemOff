--!strict

-- Every cosmetic in the game (stage 8): glove skins, spring styles, hit effects, splash effects, comic text sets and
-- titles. Adding an item is one entry in the list below. Cosmetics only change how things look, never how the game
-- plays. What an item costs in the coin shop comes from its rarity (Config.shop.prices).
--
-- Where an item comes from:
--   Default    everyone owns it from the start (one per category, except comic text and titles)
--   Shop       sold for coins in the coin shop, and the pool that boxes draw from
--   Pass       a Battle Pass reward (which season and tier is listed in Seasons.luau), never sold for coins and never
--              in boxes
--   Robux      a Robux-only exclusive (stage 10), never in the coin shop or boxes
--   Milestone  a title earned by reaching a number of wins, knock-offs or finished weekly quest sets, never sold
local Config = require(script.Parent.Parent.Config)

export type Category = "Glove" | "Spring" | "HitEffect" | "Splash" | "ComicText" | "Title"
export type Rarity = "Common" | "Rare" | "Epic" | "Legendary"
export type Source = "Default" | "Shop" | "Pass" | "Robux" | "Milestone"

-- A glove skin: the glove's colour and material, the cuff's colour, an optional thumb colour, and for the flashier
-- ones sparkles around the glove, or a glove that slowly runs through every colour.
export type GloveLook = {
	motif: string?,
	glove: Color3,
	cuff: Color3,
	thumb: Color3?,
	material: Enum.Material,
	sparkles: Color3?,
	rainbow: boolean?,
}

-- A spring style: its pieces take the colours in turn (two colours make candy stripes), and it is a zigzag or a coil.
export type SpringLook = {
	colors: { Color3 },
	material: Enum.Material,
	shape: "Zigzag" | "Coil",
	thickness: number,
}

-- A hit effect: the comic star (its points, edge, fill and middle), the ring that spreads out, and the sparks. The
-- flashier ones add extra glitter, or run the star and sparks through every colour.
export type HitLook = {
	accent: string?,
	points: number,
	edge: Color3,
	fill: Color3,
	core: Color3,
	ring: Color3,
	sparks: Color3,
	glitter: boolean?,
	rainbow: boolean?,
}

-- A splash effect: the colours of the drops, the spray and the foam, and for the flashier ones sparkles in the spray.
export type SplashLook = {
	bubbles: boolean?,
	crown: boolean?,
	drops: Color3,
	dropsFade: Color3,
	spray: Color3,
	foam: Color3,
	sparkles: Color3?,
}

-- A comic text set: the word for a light, a medium and a heavy hit, and the colours they are drawn in.
export type ComicLook = {
	light: string,
	medium: string,
	heavy: string,
	color: Color3,
	outline: Color3,
}

-- A title: the words shown next to the player's name. A milestone title also has the number that earns it: a number of
-- wins, of knock-offs, or of weekly quest sets finished. A Battle Pass title has none (its tier earns it).
export type TitleLook = {
	text: string,
	stat: ("wins" | "knockOffs" | "questSets")?,
	count: number?,
}

export type Item = {
	id: string,
	name: string,
	category: Category,
	rarity: Rarity,
	source: Source,
	-- Where it is listed in its category, lowest first.
	order: number,
	glove: GloveLook?,
	spring: SpringLook?,
	hit: HitLook?,
	splash: SplashLook?,
	comic: ComicLook?,
	title: TitleLook?,
}

local function rgb(red: number, green: number, blue: number): Color3
	return Color3.fromRGB(red, green, blue)
end

local WHITE = rgb(250, 250, 250)
local INK = rgb(25, 25, 40)

local CATEGORIES: { Category } = { "Glove", "Spring", "HitEffect", "Splash", "ComicText", "Title" }
local RARITIES: { Rarity } = { "Common", "Rare", "Epic", "Legendary" }

-- The colour each rarity is shown in.
local RARITY_COLORS: { [Rarity]: Color3 } = {
	Common = rgb(176, 180, 190),
	Rare = rgb(70, 150, 255),
	Epic = rgb(176, 90, 255),
	Legendary = rgb(255, 190, 30),
}

local items: { Item } = {
	-- Glove skins
	{
		id = "glove_classic",
		name = "Classic Red",
		category = "Glove",
		rarity = "Common",
		source = "Default",
		order = 0,
		glove = { glove = rgb(226, 38, 44), cuff = WHITE, material = Enum.Material.SmoothPlastic },
	},
	{
		id = "glove_ocean",
		name = "Ocean Blue",
		category = "Glove",
		rarity = "Common",
		source = "Shop",
		order = 1,
		glove = { motif = "Seam", glove = rgb(36, 118, 232), cuff = WHITE, material = Enum.Material.SmoothPlastic },
	},
	{
		id = "glove_lime",
		name = "Lime Pop",
		category = "Glove",
		rarity = "Rare",
		source = "Shop",
		order = 2,
		glove = {
			motif = "Citrus",
			glove = rgb(132, 222, 52),
			cuff = rgb(40, 44, 70),
			material = Enum.Material.SmoothPlastic,
		},
	},
	{
		id = "glove_coconut",
		name = "Coconut Crusher",
		category = "Glove",
		rarity = "Common",
		source = "Pass",
		order = 3,
		glove = {
			glove = rgb(122, 80, 48),
			cuff = rgb(244, 230, 196),
			thumb = rgb(244, 230, 196),
			material = Enum.Material.SmoothPlastic,
		},
	},
	{
		id = "glove_shark",
		name = "Shark Bite",
		category = "Glove",
		rarity = "Rare",
		source = "Pass",
		order = 4,
		glove = { glove = rgb(104, 126, 150), cuff = WHITE, thumb = WHITE, material = Enum.Material.SmoothPlastic },
	},
	{
		id = "glove_gold",
		name = "Golden Knuckle",
		category = "Glove",
		rarity = "Legendary",
		source = "Shop",
		order = 5,
		glove = {
			motif = "Star",
			glove = rgb(255, 190, 40),
			cuff = WHITE,
			material = Enum.Material.Metal,
			sparkles = rgb(255, 236, 150),
		},
	},
	{
		id = "glove_lava",
		name = "Lava Fist",
		category = "Glove",
		rarity = "Legendary",
		source = "Pass",
		order = 6,
		glove = {
			glove = rgb(255, 86, 20),
			cuff = rgb(50, 30, 30),
			material = Enum.Material.Neon,
			sparkles = rgb(255, 170, 60),
		},
	},
	{
		id = "glove_galaxy",
		name = "Galaxy Glove",
		category = "Glove",
		rarity = "Legendary",
		source = "Robux",
		order = 7,
		glove = {
			glove = rgb(96, 50, 190),
			cuff = rgb(30, 24, 60),
			material = Enum.Material.SmoothPlastic,
			sparkles = rgb(255, 160, 240),
			motif = "Nebula",
		},
	},
	{
		id = "glove_coral",
		name = "Coral Reef",
		category = "Glove",
		rarity = "Rare",
		source = "Pass",
		order = 8,
		glove = { glove = rgb(255, 112, 120), cuff = rgb(40, 190, 180), material = Enum.Material.SmoothPlastic },
	},
	{
		id = "glove_jelly",
		name = "Jellyfish",
		category = "Glove",
		rarity = "Epic",
		source = "Pass",
		order = 9,
		glove = {
			glove = rgb(255, 150, 220),
			cuff = rgb(190, 120, 255),
			material = Enum.Material.Glass,
			sparkles = rgb(255, 210, 245),
		},
	},
	{
		id = "glove_tiki",
		name = "Tiki Fist",
		category = "Glove",
		rarity = "Epic",
		source = "Pass",
		order = 10,
		glove = {
			glove = rgb(150, 96, 54),
			cuff = rgb(255, 140, 40),
			thumb = rgb(80, 190, 80),
			material = Enum.Material.Wood,
			sparkles = rgb(255, 200, 90),
		},
	},
	{
		id = "glove_kraken",
		name = "Kraken Grip",
		category = "Glove",
		rarity = "Legendary",
		source = "Pass",
		order = 11,
		glove = {
			glove = rgb(40, 230, 210),
			cuff = rgb(60, 20, 90),
			thumb = rgb(150, 60, 200),
			material = Enum.Material.Neon,
			sparkles = rgb(190, 120, 255),
		},
	},

	-- Spring styles
	{
		id = "spring_steel",
		name = "Steel Zigzag",
		category = "Spring",
		rarity = "Common",
		source = "Default",
		order = 0,
		spring = { colors = { rgb(190, 196, 206) }, material = Enum.Material.Metal, shape = "Zigzag", thickness = 0.28 },
	},
	{
		id = "spring_candy",
		name = "Candy Cane",
		category = "Spring",
		rarity = "Common",
		source = "Shop",
		order = 1,
		spring = {
			colors = { rgb(230, 40, 50), WHITE },
			material = Enum.Material.SmoothPlastic,
			shape = "Zigzag",
			thickness = 0.34,
		},
	},
	{
		id = "spring_copper",
		name = "Copper Coil",
		category = "Spring",
		rarity = "Rare",
		source = "Shop",
		order = 2,
		spring = { colors = { rgb(205, 120, 60) }, material = Enum.Material.Metal, shape = "Coil", thickness = 0.22 },
	},
	{
		id = "spring_neon",
		name = "Neon Zap",
		category = "Spring",
		rarity = "Epic",
		source = "Pass",
		order = 3,
		spring = {
			colors = { rgb(60, 230, 255), rgb(255, 80, 220) },
			material = Enum.Material.Neon,
			shape = "Zigzag",
			thickness = 0.24,
		},
	},
	{
		id = "spring_seaweed",
		name = "Seaweed Twist",
		category = "Spring",
		rarity = "Rare",
		source = "Pass",
		order = 4,
		spring = {
			colors = { rgb(40, 150, 70), rgb(120, 210, 90) },
			material = Enum.Material.SmoothPlastic,
			shape = "Coil",
			thickness = 0.24,
		},
	},
	{
		id = "spring_shell",
		name = "Seashell Swirl",
		category = "Spring",
		rarity = "Epic",
		source = "Pass",
		order = 5,
		spring = {
			colors = { rgb(255, 170, 190), rgb(255, 240, 220) },
			material = Enum.Material.Glass,
			shape = "Coil",
			thickness = 0.3,
		},
	},

	-- Hit effects
	{
		id = "hit_star",
		name = "Comic Star",
		category = "HitEffect",
		rarity = "Common",
		source = "Default",
		order = 0,
		hit = {
			points = 8,
			edge = INK,
			fill = rgb(255, 214, 40),
			core = rgb(255, 140, 30),
			ring = rgb(255, 244, 214),
			sparks = rgb(255, 226, 120),
		},
	},
	{
		id = "hit_ice",
		name = "Ice Pop",
		category = "HitEffect",
		rarity = "Common",
		source = "Shop",
		order = 1,
		hit = {
			points = 8,
			edge = rgb(20, 50, 90),
			accent = "Ice",
			fill = rgb(150, 225, 255),
			core = WHITE,
			ring = rgb(200, 240, 255),
			sparks = rgb(170, 235, 255),
		},
	},
	{
		id = "hit_bubblegum",
		name = "Bubblegum Burst",
		category = "HitEffect",
		rarity = "Epic",
		source = "Shop",
		order = 2,
		hit = {
			points = 12,
			edge = rgb(90, 20, 60),
			accent = "Bubbles",
			fill = rgb(255, 120, 190),
			core = rgb(255, 220, 240),
			ring = rgb(255, 190, 225),
			sparks = rgb(255, 150, 210),
			glitter = true,
		},
	},
	{
		id = "hit_thunder",
		name = "Thunderclap",
		category = "HitEffect",
		rarity = "Epic",
		source = "Pass",
		order = 3,
		hit = {
			points = 16,
			edge = rgb(30, 10, 70),
			fill = rgb(150, 92, 255),
			core = rgb(240, 240, 255),
			ring = rgb(200, 180, 255),
			sparks = rgb(120, 220, 255),
			glitter = true,
		},
	},
	{
		id = "hit_rainbow",
		name = "Rainbow Blast",
		category = "HitEffect",
		rarity = "Legendary",
		source = "Robux",
		order = 4,
		hit = {
			points = 16,
			edge = INK,
			fill = rgb(255, 80, 80),
			core = WHITE,
			ring = WHITE,
			sparks = WHITE,
			glitter = true,
			rainbow = true,
		},
	},
	{
		id = "hit_sunset",
		name = "Sunset Smash",
		category = "HitEffect",
		rarity = "Rare",
		source = "Pass",
		order = 5,
		hit = {
			points = 12,
			edge = rgb(90, 30, 40),
			fill = rgb(255, 140, 60),
			core = rgb(255, 230, 120),
			ring = rgb(255, 170, 190),
			sparks = rgb(255, 120, 150),
		},
	},
	{
		id = "hit_starfish",
		name = "Starfish Slam",
		category = "HitEffect",
		rarity = "Epic",
		source = "Pass",
		order = 6,
		hit = {
			points = 20,
			edge = rgb(110, 30, 70),
			fill = rgb(255, 120, 170),
			core = rgb(255, 236, 110),
			ring = rgb(255, 214, 150),
			sparks = rgb(255, 230, 120),
			glitter = true,
		},
	},

	-- Splash effects
	{
		id = "splash_classic",
		name = "Big Splash",
		category = "Splash",
		rarity = "Common",
		source = "Default",
		order = 0,
		splash = {
			drops = rgb(235, 248, 255),
			dropsFade = rgb(150, 210, 245),
			spray = rgb(235, 248, 255),
			foam = rgb(240, 250, 255),
		},
	},
	{
		id = "splash_bubbles",
		name = "Bubble Bath",
		category = "Splash",
		rarity = "Common",
		source = "Shop",
		order = 1,
		splash = {
			bubbles = true,
			drops = rgb(255, 210, 240),
			dropsFade = rgb(200, 235, 255),
			spray = rgb(255, 235, 250),
			foam = rgb(255, 225, 245),
		},
	},
	{
		id = "splash_lagoon",
		name = "Lagoon",
		category = "Splash",
		rarity = "Rare",
		source = "Shop",
		order = 2,
		splash = {
			crown = true,
			drops = rgb(90, 230, 180),
			dropsFade = rgb(30, 170, 150),
			spray = rgb(190, 255, 230),
			foam = rgb(140, 240, 205),
		},
	},
	{
		id = "splash_ink",
		name = "Squid Ink",
		category = "Splash",
		rarity = "Rare",
		source = "Pass",
		order = 3,
		splash = {
			drops = rgb(70, 40, 110),
			dropsFade = rgb(25, 20, 40),
			spray = rgb(120, 90, 160),
			foam = rgb(60, 40, 90),
		},
	},
	{
		id = "splash_gold",
		name = "Treasure Splash",
		category = "Splash",
		rarity = "Epic",
		source = "Pass",
		order = 4,
		splash = {
			drops = rgb(255, 214, 80),
			dropsFade = rgb(255, 160, 20),
			spray = rgb(255, 240, 180),
			foam = rgb(255, 225, 130),
			sparkles = rgb(255, 240, 150),
		},
	},
	{
		id = "splash_cherry",
		name = "Cherry Splash",
		category = "Splash",
		rarity = "Rare",
		source = "Pass",
		order = 5,
		splash = {
			drops = rgb(255, 80, 90),
			dropsFade = rgb(190, 20, 50),
			spray = rgb(255, 170, 175),
			foam = rgb(255, 130, 140),
		},
	},
	{
		id = "splash_pearl",
		name = "Pearl Splash",
		category = "Splash",
		rarity = "Epic",
		source = "Pass",
		order = 6,
		splash = {
			drops = rgb(240, 225, 255),
			dropsFade = rgb(190, 160, 235),
			spray = rgb(250, 245, 255),
			foam = rgb(225, 210, 250),
			sparkles = rgb(255, 245, 255),
		},
	},

	-- Comic text sets (no free default: the slot starts empty)
	{
		id = "text_classic",
		name = "Classic Comic",
		category = "ComicText",
		rarity = "Common",
		source = "Shop",
		order = 1,
		comic = { light = "POW!", medium = "BAM!", heavy = "WHAM!", color = rgb(235, 40, 40), outline = INK },
	},
	{
		id = "text_bonk",
		name = "Bonk Squad",
		category = "ComicText",
		rarity = "Rare",
		source = "Shop",
		order = 2,
		comic = { light = "BOP!", medium = "BONK!", heavy = "KA-BONK!", color = rgb(255, 130, 20), outline = INK },
	},
	{
		id = "text_tropical",
		name = "Tropical Punch",
		category = "ComicText",
		rarity = "Epic",
		source = "Shop",
		order = 3,
		comic = {
			light = "MANGO!",
			medium = "COCONUT!",
			heavy = "PINEAPPLE!",
			color = rgb(120, 220, 40),
			outline = rgb(20, 60, 20),
		},
	},
	{
		id = "text_splash",
		name = "Splash Zone",
		category = "ComicText",
		rarity = "Common",
		source = "Pass",
		order = 4,
		comic = { light = "SPLISH!", medium = "SPLASH!", heavy = "SPLOOSH!", color = rgb(40, 150, 255), outline = INK },
	},
	{
		id = "text_ringside",
		name = "Ringside",
		category = "ComicText",
		rarity = "Rare",
		source = "Pass",
		order = 5,
		comic = { light = "JAB!", medium = "HOOK!", heavy = "KNOCKOUT!", color = rgb(255, 196, 40), outline = INK },
	},
	{
		id = "text_mega",
		name = "Mega Punch",
		category = "ComicText",
		rarity = "Epic",
		source = "Robux",
		order = 6,
		comic = {
			light = "WHAP!",
			medium = "SMASH!",
			heavy = "MEGA PUNCH!",
			color = rgb(190, 80, 255),
			outline = rgb(40, 10, 60),
		},
	},
	{
		id = "text_surf",
		name = "Surf Club",
		category = "ComicText",
		rarity = "Rare",
		source = "Pass",
		order = 7,
		comic = {
			light = "SWOOSH!",
			medium = "BREAKER!",
			heavy = "TIDAL WAVE!",
			color = rgb(40, 210, 230),
			outline = rgb(10, 40, 70),
		},
	},
	{
		id = "text_volcano",
		name = "Volcano",
		category = "ComicText",
		rarity = "Rare",
		source = "Pass",
		order = 8,
		comic = {
			light = "SIZZLE!",
			medium = "KABOOM!",
			heavy = "ERUPTION!",
			color = rgb(255, 110, 30),
			outline = rgb(60, 15, 10),
		},
	},

	-- Titles (earned, never sold)
	{
		id = "title_wins10",
		name = "Contender",
		category = "Title",
		rarity = "Common",
		source = "Milestone",
		order = 1,
		title = { text = "Contender", stat = "wins", count = 10 },
	},
	{
		id = "title_wins50",
		name = "Champion",
		category = "Title",
		rarity = "Rare",
		source = "Milestone",
		order = 2,
		title = { text = "Champion", stat = "wins", count = 50 },
	},
	{
		id = "title_wins100",
		name = "Heavyweight",
		category = "Title",
		rarity = "Epic",
		source = "Milestone",
		order = 3,
		title = { text = "Heavyweight", stat = "wins", count = 100 },
	},
	{
		id = "title_wins500",
		name = "Legend of the Ring",
		category = "Title",
		rarity = "Legendary",
		source = "Milestone",
		order = 4,
		title = { text = "Legend of the Ring", stat = "wins", count = 500 },
	},
	{
		id = "title_ko25",
		name = "Splash Maker",
		category = "Title",
		rarity = "Common",
		source = "Milestone",
		order = 5,
		title = { text = "Splash Maker", stat = "knockOffs", count = 25 },
	},
	{
		id = "title_ko100",
		name = "Knockout Artist",
		category = "Title",
		rarity = "Rare",
		source = "Milestone",
		order = 6,
		title = { text = "Knockout Artist", stat = "knockOffs", count = 100 },
	},
	{
		id = "title_ko500",
		name = "Wave Maker",
		category = "Title",
		rarity = "Epic",
		source = "Milestone",
		order = 7,
		title = { text = "Wave Maker", stat = "knockOffs", count = 500 },
	},
	{
		id = "title_ko2000",
		name = "Tsunami",
		category = "Title",
		rarity = "Legendary",
		source = "Milestone",
		order = 8,
		title = { text = "Tsunami", stat = "knockOffs", count = 2000 },
	},
	{
		id = "title_quests1",
		name = "Go-Getter",
		category = "Title",
		rarity = "Common",
		source = "Milestone",
		order = 9,
		title = { text = "Go-Getter", stat = "questSets", count = 1 },
	},
	{
		id = "title_quests5",
		name = "Busy Bee",
		category = "Title",
		rarity = "Rare",
		source = "Milestone",
		order = 10,
		title = { text = "Busy Bee", stat = "questSets", count = 5 },
	},
	{
		id = "title_quests12",
		name = "Unstoppable",
		category = "Title",
		rarity = "Epic",
		source = "Milestone",
		order = 11,
		title = { text = "Unstoppable", stat = "questSets", count = 12 },
	},
	{
		id = "title_quests25",
		name = "Quest Legend",
		category = "Title",
		rarity = "Legendary",
		source = "Milestone",
		order = 12,
		title = { text = "Quest Legend", stat = "questSets", count = 25 },
	},
	-- Battle Pass titles (season 1, free track)
	{
		id = "title_beach",
		name = "Beach Brawler",
		category = "Title",
		rarity = "Common",
		source = "Pass",
		order = 13,
		title = { text = "Beach Brawler" },
	},
	{
		id = "title_tide",
		name = "Tide Turner",
		category = "Title",
		rarity = "Rare",
		source = "Pass",
		order = 14,
		title = { text = "Tide Turner" },
	},
	{
		id = "title_splashstar",
		name = "Splashdown Star",
		category = "Title",
		rarity = "Epic",
		source = "Pass",
		order = 15,
		title = { text = "Splashdown Star" },
	},
}

local byId: { [string]: Item } = {}
local defaults: { [Category]: string } = {}
for _, item in items do
	assert(byId[item.id] == nil, `Catalogue: the id {item.id} is used twice`)
	byId[item.id] = item
	if item.source == "Default" then
		assert(defaults[item.category] == nil, `Catalogue: two defaults for {item.category}`)
		defaults[item.category] = item.id
	end
end

local Catalogue = {
	CATEGORIES = CATEGORIES,
	RARITIES = RARITIES,
}

function Catalogue.item(id: string): Item?
	return byId[id]
end

-- Every item in one category, in their order.
function Catalogue.inCategory(category: Category): { Item }
	local list: { Item } = {}
	for _, item in items do
		if item.category == category then
			table.insert(list, item)
		end
	end
	table.sort(list, function(a, b)
		return a.order < b.order
	end)
	return list
end

-- Every item.
function Catalogue.all(): { Item }
	return table.clone(items)
end

-- The item everyone owns in a category from the start, or "" for comic text and titles, whose slot starts empty.
function Catalogue.default(category: Category): string
	return defaults[category] or ""
end

-- Whether a category's slot can be left empty (only comic text and titles; every other slot always holds something).
function Catalogue.canBeEmpty(category: Category): boolean
	return defaults[category] == nil
end

-- What an item costs in the coin shop, or nil if it is not sold for coins.
function Catalogue.price(item: Item): number?
	if item.source ~= "Shop" then
		return nil
	end
	return Config.shop.prices[item.rarity]
end

-- What an item of its rarity costs in the coin shop, whether or not it is sold there. An item a player gets again (from
-- a box or the Battle Pass) is paid out as a share of this (Config.shop.duplicateShare).
function Catalogue.worth(item: Item): number
	return Config.shop.prices[item.rarity]
end

-- The items of a category that the coin shop sells, in their order.
function Catalogue.forSale(category: Category): { Item }
	local list: { Item } = {}
	for _, item in Catalogue.inCategory(category) do
		if Catalogue.price(item) ~= nil then
			table.insert(list, item)
		end
	end
	return list
end

-- The colour a rarity is shown in.
function Catalogue.rarityColor(rarity: Rarity): Color3
	return RARITY_COLORS[rarity]
end

-- The free default item of a category that has one.
local function defaultOf(category: Category): Item
	return byId[defaults[category]]
end

-- The look of an item in its category, or the category's default look for an id that is not one (an item that was
-- removed, or an empty slot).
function Catalogue.gloveLook(id: string): GloveLook
	local item = byId[id]
	return (if item ~= nil and item.glove ~= nil then item.glove else defaultOf("Glove").glove :: GloveLook)
end

function Catalogue.springLook(id: string): SpringLook
	local item = byId[id]
	return (if item ~= nil and item.spring ~= nil then item.spring else defaultOf("Spring").spring :: SpringLook)
end

function Catalogue.hitLook(id: string): HitLook
	local item = byId[id]
	return (if item ~= nil and item.hit ~= nil then item.hit else defaultOf("HitEffect").hit :: HitLook)
end

function Catalogue.splashLook(id: string): SplashLook
	local item = byId[id]
	return (if item ~= nil and item.splash ~= nil then item.splash else defaultOf("Splash").splash :: SplashLook)
end

-- The comic text set, or nil for an empty slot (no word on hits).
function Catalogue.comicLook(id: string): ComicLook?
	local item = byId[id]
	return if item ~= nil then item.comic else nil
end

-- The title's look, or nil for no title.
function Catalogue.titleLook(id: string): TitleLook?
	local item = byId[id]
	return if item ~= nil then item.title else nil
end

return Catalogue
