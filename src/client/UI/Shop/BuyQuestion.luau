--!strict

-- The question before an expensive purchase: the item's picture and name, its price, how many coins it would leave, and
-- a grey Cancel and a green Buy well apart. After Buy it stays, with both buttons waiting, until the server has
-- answered.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local ShopRules = require(ReplicatedStorage.Shared.Game.ShopRules)
local ShopText = require(ReplicatedStorage.Shared.Game.ShopText)
local Vide = require(ReplicatedStorage.Packages.Vide)
local ItemPicture = require(script.Parent.ItemPicture)
local Overlay = require(script.Parent.Overlay)
local ShopContext = require(script.Parent.ShopContext)
local ShopStyle = require(script.Parent.ShopStyle)

local create = Vide.create

-- Its largest size, the room along its edges, and the size of its picture and its buttons, in pixels.
local LARGEST = Vector2.new(560, 326)
local EDGE = 18
local PICTURE = 200
local BUTTON = 60

local function BuyQuestion(shop: ShopContext.Shop, item: Catalogue.Item): Instance
	local desk = shop.desk
	local price = Catalogue.price(item) or 0
	local function waiting(): boolean
		return desk.waitingFor() ~= ""
	end
	-- The coins the player has at this moment count: a payout may come in while they read. But once they said yes the
	-- words stay as they are, because the price may be taken off a moment before the answer is here.
	local balance = ""
	local function balanceWords(): string
		if not waiting() or balance == "" then
			balance = ShopText.balanceAfter(ShopRules.left(desk.coins(), price))
		end
		return balance
	end
	local function label(text: () -> string): Instance
		return ShopStyle.text({
			Name = "Label",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -16, 0, 30),
			TextColor3 = ShopStyle.WHITE,
			Text = text,
		})
	end
	return Overlay({
		name = "Question",
		size = function(): Vector2
			return LARGEST:Min(shop.layout().size - Vector2.new(24, 20))
		end,
		layer = 30,
		onCancel = desk.cancel,
		first = "Cancel",
		content = {
			ItemPicture.still(item, {
				Position = UDim2.fromOffset(EDGE, EDGE),
				Size = UDim2.new(0, PICTURE, 1, -(EDGE + BUTTON + 2 * EDGE)),
			}),
			create("Frame")({
				Name = "Words",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -EDGE, 0, EDGE),
				Size = UDim2.new(1, -(PICTURE + 3 * EDGE), 1, -(EDGE + BUTTON + 2 * EDGE)),
				BackgroundTransparency = 1,
				ShopStyle.text({
					Name = "Question",
					Size = UDim2.new(1, 0, 1, -98),
					TextWrapped = true,
					Text = ShopText.buyQuestion(item),
				}),
				create("Frame")({
					Name = "Price",
					AnchorPoint = Vector2.new(0.5, 1),
					Position = UDim2.new(0.5, 0, 1, -38),
					Size = UDim2.fromOffset(0, 46),
					AutomaticSize = Enum.AutomaticSize.X,
					BackgroundColor3 = ShopStyle.GOLD:Lerp(ShopStyle.WHITE, 0.5),
					BorderSizePixel = 0,
					ShopStyle.corner(16),
					create("UIPadding")({ PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 16) }),
					ShopStyle.row(8),
					ShopStyle.coin(28, { LayoutOrder = 1 }),
					ShopStyle.text({
						Name = "Amount",
						LayoutOrder = 2,
						Size = UDim2.fromOffset(0, 28),
						TextSize = 27,
						Text = ShopText.coins(price),
					}),
				}),
				ShopStyle.text({
					Name = "Balance",
					AnchorPoint = Vector2.new(0.5, 1),
					Position = UDim2.fromScale(0.5, 1),
					Size = UDim2.new(1, 0, 0, 22),
					TextColor3 = ShopStyle.SOFT,
					Text = balanceWords,
				}),
			}),
			ShopStyle.button({
				Name = "Cancel",
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, EDGE, 1, -EDGE),
				Size = UDim2.new(0.5, -EDGE - 12, 0, BUTTON),
				Color = ShopStyle.GREY,
				Activated = desk.cancel,
				label(function(): string
					return "Cancel"
				end),
			}),
			ShopStyle.button({
				Name = "Buy",
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -EDGE, 1, -EDGE),
				Size = UDim2.new(0.5, -EDGE - 12, 0, BUTTON),
				Color = function(): Color3
					return if waiting() then ShopStyle.GREY else ShopStyle.GREEN
				end,
				Activated = desk.confirm,
				label(function(): string
					return if waiting() then "..." else "Buy"
				end),
			}),
		},
	})
end

return BuyQuestion
