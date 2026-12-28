--!strict

-- An item's button in the shop, which says what pressing it does for this player: buy it for its price (green, or grey
-- while they are short of coins), put it on (blue), or nothing because they are wearing it (light green with a tick). An
-- exclusive's button shows its Robux price, or "Coming soon". While the server's answer about the item is on its way it
-- shows dots. It is only in the item's own window. An item's card has a label with the same words, which is no button.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local HudText = require(ReplicatedStorage.Shared.Game.HudText)
local Offers = require(ReplicatedStorage.Shared.Game.Offers)
local ShopDesk = require(ReplicatedStorage.Shared.Game.ShopDesk)
local ShopRules = require(ReplicatedStorage.Shared.Game.ShopRules)
local ShopText = require(ReplicatedStorage.Shared.Game.ShopText)
local Vide = require(ReplicatedStorage.Packages.Vide)
local Prices = require(script.Parent.Parent.Parent.Shop.Prices)
local ShopActions = require(script.Parent.Parent.Parent.Shop.ShopActions)
local ShopStyle = require(script.Parent.ShopStyle)

local derive = Vide.derive

local ActionButton = {}

-- What a card says at its bottom: the item's price (a coin and the number, or its Robux price), "Owned", or a tick and
-- "Equipped". Only words: pressing the card opens the item's window, and nothing is bought from here. Its letters are
-- `letters` pixels tall; `props` say where it goes.
function ActionButton.label(desk: ShopDesk.Desk, item: Catalogue.Item, letters: number, props: { [any]: any }): Instance
	local exclusive = Offers.exclusive(item.id)
	local price = Catalogue.price(item) or 0
	local action = derive(function(): ShopRules.Action
		return desk.action(item)
	end)
	props.Name = props.Name or "PriceLabel"
	props.BackgroundTransparency = 1
	table.insert(props, ShopStyle.row(math.floor(letters * 0.3)))
	table.insert(
		props,
		ShopStyle.tick(letters, ShopStyle.WORN_INK, {
			LayoutOrder = 1,
			Visible = function(): boolean
				return action() == "Equipped"
			end,
		})
	)
	table.insert(
		props,
		ShopStyle.coin(letters, {
			LayoutOrder = 1,
			Visible = function(): boolean
				local now = action()
				return now == "Buy" or now == "TooPoor"
			end,
		})
	)
	table.insert(
		props,
		ShopStyle.text({
			Name = "Label",
			LayoutOrder = 2,
			Size = UDim2.fromOffset(0, letters),
			TextSize = letters,
			TextColor3 = function(): Color3
				local now = action()
				if now == "Equipped" then
					return ShopStyle.WORN_INK
				elseif now == "Equip" then
					return ShopStyle.BLUE
				end
				-- (Softer while the player is short of coins.)
				return if now == "Buy" or now == "Robux" then ShopStyle.NAVY else ShopStyle.SOFT
			end,
			Text = function(): string
				local now = action()
				if now == "Equipped" then
					return "Equipped"
				elseif now == "Equip" then
					return "Owned"
				elseif now == "Robux" and exclusive ~= nil then
					return ShopText.robuxPrice(Prices.of("Pass", exclusive.passId))
				end
				return if now == "Buy" or now == "TooPoor" then HudText.number(price) else "..."
			end,
		})
	)
	return Vide.create("Frame")(props)
end

-- The button of a Robux offer (a developer product or a game pass): its price, or "Coming soon" in grey while it cannot
-- be bought. Pressing a price opens Roblox's own purchase prompt. `props` say where it goes; `letters` is the height of
-- its letters in pixels.
function ActionButton.offer(
	kind: Offers.Kind,
	id: number,
	letters: number,
	say: (words: string) -> (),
	props: { [any]: any }
): Instance
	local function price(): Offers.Price
		return Prices.of(kind, id)
	end
	props.Name = props.Name or "Price"
	props.Color = function(): Color3
		local now = price()
		return if now == "Soon" or now == "Asking" then ShopStyle.GREY else ShopStyle.GREEN
	end
	props.Activated = function()
		if price() == "Soon" or not ShopActions.buyWithRobux(kind, id) then
			say(ShopText.COMING_SOON)
		end
	end
	table.insert(
		props,
		ShopStyle.text({
			Name = "Label",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -12, 0, letters),
			TextColor3 = ShopStyle.WHITE,
			Text = function(): string
				return ShopText.robuxPrice(price())
			end,
		})
	)
	return ShopStyle.button(props)
end

-- The button that buys an item for coins, or puts it on.
local function forCoins(desk: ShopDesk.Desk, item: Catalogue.Item, letters: number, props: { [any]: any }): Instance
	local price = Catalogue.price(item) or 0
	local action = derive(function(): ShopRules.Action
		return desk.action(item)
	end)
	local waiting = derive(function(): boolean
		return desk.waitingFor() == item.id
	end)
	local function priced(): boolean
		local now = action()
		return not waiting() and (now == "Buy" or now == "TooPoor")
	end
	local function worn(): boolean
		return not waiting() and action() == "Equipped"
	end
	props.Name = props.Name or "Action"
	props.Color = function(): Color3
		local now = action()
		if now == "Buy" then
			return ShopStyle.GREEN
		elseif now == "Equip" then
			return ShopStyle.BLUE
		end
		return if now == "Equipped" then ShopStyle.WORN else ShopStyle.GREY
	end
	props.Activated = function()
		desk.press(item)
	end
	table.insert(props, ShopStyle.row(math.floor(letters * 0.3)))
	table.insert(
		props,
		ShopStyle.tick(letters, ShopStyle.WORN_INK, {
			LayoutOrder = 1,
			Visible = worn,
		})
	)
	table.insert(
		props,
		ShopStyle.coin(math.floor(letters * 1.1), {
			LayoutOrder = 3,
			Visible = priced,
		})
	)
	table.insert(
		props,
		ShopStyle.text({
			Name = "Label",
			LayoutOrder = 2,
			Size = UDim2.fromOffset(0, letters),
			TextSize = letters,
			TextColor3 = function(): Color3
				return if action() == "Equipped" then ShopStyle.WORN_INK else ShopStyle.WHITE
			end,
			Text = function(): string
				if waiting() then
					return "..."
				end
				local now = action()
				if now == "Buy" then
					return `Buy • {HudText.number(price)}`
				elseif now == "TooPoor" then
					return HudText.number(price)
				end
				return if now == "Equip" or now == "Equipped" then now else "..."
			end,
		})
	)
	return ShopStyle.button(props)
end

-- The button of an item, with letters `letters` pixels tall. `props` say where it goes.
function ActionButton.new(
	desk: ShopDesk.Desk,
	item: Catalogue.Item,
	letters: number,
	say: (words: string) -> (),
	props: { [any]: any }
): Instance
	local exclusive = Offers.exclusive(item.id)
	if exclusive == nil then
		return forCoins(desk, item, letters, props)
	end
	-- An exclusive is sold for Robux until the player owns it.
	local owned = derive(function(): boolean
		local now = desk.action(item)
		return now == "Equip" or now == "Equipped"
	end)
	local place = table.clone(props)
	place.Visible = function(): boolean
		return not owned()
	end
	props.Visible = owned
	return Vide.create("Frame")({
		Name = "Exclusive",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ActionButton.offer("Pass", exclusive.passId, letters, say, place),
		forCoins(desk, item, letters, props),
	})
end

return ActionButton
