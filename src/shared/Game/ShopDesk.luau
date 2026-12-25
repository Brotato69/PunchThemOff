--!strict

-- The shop's counter: what happens when a player presses an item's button. An item they own is put on; an item they can
-- pay for is bought, after a question first when it is expensive; and a player who is short of coins is told how many
-- more they need, without asking the server. While the server's answer is on its way every other press waits. The
-- counter only asks: the server decides every purchase, and the player's coins and items only change on their screen
-- once the server has changed them.
local Catalogue = require(script.Parent.Catalogue)
local Cosmetics = require(script.Parent.Cosmetics)
local PlayerProfile = require(script.Parent.PlayerProfile)
local ShopRules = require(script.Parent.ShopRules)
local ShopText = require(script.Parent.ShopText)

-- Something the counter remembers and the screen shows: called with words it keeps them, called without it gives them.
export type Source = (() -> string) & ((words: string) -> string)

export type Props = {
	-- Makes such a source: Vide's own, so the screen follows it.
	source: (first: string) -> Source,
	-- The player's data as their screen has it (nil: not loaded yet).
	profile: () -> PlayerProfile.View?,
	-- Ask the server to sell an item, or to put on one the player owns, and wait for its answer.
	buy: (id: string) -> string,
	equip: (category: Catalogue.Category, id: string) -> string,
	-- Shows a few words for a moment.
	say: (words: string) -> (),
}

export type Desk = {
	-- The player's coins.
	coins: () -> number,
	-- What an item's button does for the player now.
	action: (item: Catalogue.Item) -> ShopRules.Action,
	-- The item whose answer from the server is still on its way ("" for none).
	waitingFor: () -> string,
	-- The expensive item the player is being asked about (nil for none).
	asking: () -> Catalogue.Item?,
	-- Does what the item's button says.
	press: (item: Catalogue.Item) -> (),
	-- The player's answer to the question: yes, buy it; or no.
	confirm: () -> (),
	cancel: () -> (),
	-- The shop closed: a question still open is forgotten. (An answer still on its way is waited for.)
	close: () -> (),
}

local ShopDesk = {}

function ShopDesk.new(props: Props): Desk
	-- The ids of the item whose answer is on its way, and of the item the question is about ("" for none).
	local waitingFor = props.source("")
	local askingId = props.source("")

	local function asking(): Catalogue.Item?
		return Catalogue.item(askingId())
	end

	local function coins(): number
		local view = props.profile()
		return if view ~= nil then view.coins else 0
	end

	local function action(item: Catalogue.Item): ShopRules.Action
		return ShopRules.action(props.profile(), item)
	end

	-- Asks the server something about an item, and lets nothing else through until it has answered.
	local function ask(item: Catalogue.Item, question: () -> string, words: (answer: string) -> string)
		waitingFor(item.id)
		task.spawn(function()
			local answer = question()
			waitingFor("")
			if askingId() == item.id then
				askingId("")
			end
			local said = words(answer)
			if said ~= "" then
				props.say(said)
			end
		end)
	end

	-- Buys the item if the player can (their coins may have changed since the button was drawn), or says why not.
	local function buy(item: Catalogue.Item)
		local now = action(item)
		if now == "Buy" then
			ask(item, function(): string
				return props.buy(item.id)
			end, ShopText.afterBuy)
			return
		end
		askingId("")
		if now == "TooPoor" then
			props.say(ShopText.short(ShopRules.short(coins(), Catalogue.price(item) or 0)))
		elseif now == "Loading" then
			props.say(ShopText.afterBuy("NotReady"))
		end
	end

	return {
		coins = coins,
		action = action,
		waitingFor = waitingFor,
		asking = asking,
		press = function(item: Catalogue.Item)
			if waitingFor() ~= "" then
				return
			end
			local now = action(item)
			if now == "Equip" then
				ask(item, function(): string
					return props.equip(item.category, item.id)
				end, ShopText.afterEquip)
			elseif now == "Buy" and Cosmetics.needsConfirm(Catalogue.price(item) or 0) then
				askingId(item.id)
			else
				buy(item)
			end
		end,
		confirm = function()
			local item = asking()
			if item ~= nil and waitingFor() == "" then
				buy(item)
			end
		end,
		cancel = function()
			-- (A purchase that is already on its way cannot be called off.)
			if waitingFor() == "" then
				askingId("")
			end
		end,
		close = function()
			askingId("")
		end,
	}
end

return ShopDesk
