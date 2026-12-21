--!strict

-- The pictures of the Robux offers (stage 10), drawn with plain frames and text like the rest of the HUD: a pile of
-- coins for a coin bundle, the "2x" badge of the coin boost, and the gold star of the premium Battle Pass. Used on the
-- shop's cards, the boost badge and the reward pop-ups.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Config = require(ReplicatedStorage.Shared.Config)
local Vide = require(ReplicatedStorage.Packages.Vide)
local BurstArt = require(script.Parent.BurstArt)
local Style = require(script.Parent.Style)

local create = Vide.create

local OfferArt = {}

-- Roblox draws this character as the Robux sign.
OfferArt.ROBUX = "\u{E002}"

-- Where the coins of a pile sit, as shares of the picture, back to front: one coin for the smallest bundle, up to five
-- for the biggest.
local PILES: { { Vector2 } } = {
	{ Vector2.new(0.5, 0.5) },
	{ Vector2.new(0.36, 0.56), Vector2.new(0.64, 0.44) },
	{ Vector2.new(0.3, 0.62), Vector2.new(0.7, 0.62), Vector2.new(0.5, 0.38) },
	{ Vector2.new(0.3, 0.66), Vector2.new(0.7, 0.66), Vector2.new(0.3, 0.38), Vector2.new(0.7, 0.38) },
	{
		Vector2.new(0.26, 0.68),
		Vector2.new(0.74, 0.68),
		Vector2.new(0.26, 0.34),
		Vector2.new(0.74, 0.34),
		Vector2.new(0.5, 0.5),
	},
}

-- A pile of coins `pixels` across: `count` coins (1 to 5), each a little more than half the picture.
function OfferArt.coins(pixels: number, count: number): Frame
	local pile = PILES[math.clamp(count, 1, #PILES)]
	local coinSize = math.floor(pixels * (if #pile == 1 then 0.8 else 0.56))
	local coins: { Instance } = {}
	for index, spot in pile do
		table.insert(
			coins,
			Style.coin(coinSize, {
				Name = `Coin{index}`,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(spot.X, spot.Y),
				ZIndex = index,
			})
		)
	end
	return create("Frame")({
		Name = "Coins",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		coins,
	}) :: Frame
end

-- The coin boost's badge `pixels` across: an orange circle with "2x" on it.
function OfferArt.boost(pixels: number): Frame
	return create("Frame")({
		Name = "Boost",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(pixels, pixels),
		BackgroundColor3 = Style.ORANGE,
		BorderSizePixel = 0,
		create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
		create("UIStroke")({ Color = Style.OUTLINE, Thickness = math.max(1.5, pixels / 18) }),
		Style.text({
			Name = "Factor",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.54),
			Size = UDim2.fromScale(0.8, 0.5),
			Comic = true,
			StrokeThickness = math.max(1.5, pixels / 24),
			Text = `{Config.robux.boost.factor}x`,
		}),
	}) :: Frame
end

-- The premium Battle Pass's picture `pixels` across: a gold comic star with "PASS" on it.
function OfferArt.premium(pixels: number): Frame
	local look: Catalogue.HitLook = {
		points = 12,
		edge = Style.OUTLINE,
		fill = Style.GOLD,
		core = Style.YELLOW,
		ring = Style.GOLD,
		sparks = Style.GOLD,
	}
	return create("Frame")({
		Name = "Premium",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(pixels, pixels),
		BackgroundTransparency = 1,
		BurstArt.star(look) :: Instance,
		Style.text({
			Name = "Word",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.52),
			Size = UDim2.fromScale(0.7, 0.34),
			Comic = true,
			StrokeThickness = math.max(1.5, pixels / 30),
			ZIndex = 10,
			Text = "PASS",
		}),
	}) :: Frame
end

return OfferArt
