--!strict

-- What the lobby's menu windows (all but the Shop) share: a panel in the middle of the room below the banner, as big as
-- the screen allows up to a size of its own (see UiScale.window), that pops in when it opens; its title and a red Close
-- button at the top; and, in most, a line at the bottom for short messages, which go away by themselves.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local UiScale = require(ReplicatedStorage.Shared.Game.UiScale)
local Vide = require(ReplicatedStorage.Packages.Vide)
local ButtonIcon = require(script.Parent.ButtonIcon)
local Focus = require(script.Parent.Focus)
local Style = require(script.Parent.Style)
local ShopStyle = require(script.Parent.Shop.ShopStyle)

local create = Vide.create
local source = Vide.source
local derive = Vide.derive

local MenuWindow = {}

-- The room for the title at the top and for the message line at the bottom, and the space along the sides, in pixels.
MenuWindow.HEADER = 72
MenuWindow.FOOTER = 40
MenuWindow.PADDING = 18
-- How long a message stays, in seconds.
local MESSAGE_SECONDS = 3
-- The window pops in: it starts this much smaller and grows to its size in this many seconds.
local POP_SCALE = 0.85
MenuWindow.POP_SECONDS = 0.2

export type Props = {
	name: string,
	title: string,
	visible: () -> boolean,
	-- The size of the screen in the HUD's units, and the window's largest size.
	area: () -> Vector2,
	largest: Vector2,
	onClose: () -> (),
	-- The words on the message line ("" for none). A window without this has no such line, and keeps no room for it.
	message: (() -> string)?,
	-- What goes between the title and the message line. It fills that room.
	body: { Instance },
	-- More things placed straight in the window, where they say (in the title's row, or over everything).
	extras: { Instance }?,
}

-- A message line's words, and a function that shows new words for a few seconds.
function MenuWindow.messages(): (() -> string, (words: string) -> ())
	local message = source("")
	local shown = 0
	local function say(words: string)
		shown += 1
		local mine = shown
		message(words)
		task.delay(MESSAGE_SECONDS, function()
			if shown == mine then
				message("")
			end
		end)
	end
	return message, say
end

-- Shared surf shop colours and lettering, including the raised close button.
function MenuWindow.card(props: { [any]: any }): Instance
	props.BorderSizePixel = 0
	props.BackgroundColor3 = props.BackgroundColor3 or ShopStyle.CARD
	table.insert(props, ShopStyle.corner(props.Radius or ShopStyle.ROUND))
	table.insert(props, ShopStyle.edge(props.EdgeColor or ShopStyle.EDGE, props.EdgeThickness or 2))
	table.insert(props, ShopStyle.shadow(5))
	props.Radius = nil
	props.EdgeColor = nil
	props.EdgeThickness = nil
	return create("Frame")(props)
end

function MenuWindow.frame(title: string, onClose: () -> (), props: { [any]: any }): Instance
	local icon = if title == "Battle Pass" then "Pass" else title
	props.BackgroundColor3 = ShopStyle.NAVY
	props.BorderSizePixel = 0
	-- (A press on the window itself stays in it, instead of punching in the lobby behind it; and a controller's selection
	-- stays in it, instead of walking on to the HUD's buttons.)
	props.Active = true
	table.insert(props, Focus.INSIDE)
	table.insert(props, ShopStyle.corner(ShopStyle.WINDOW_ROUND))
	table.insert(props, ShopStyle.shadow(16))
	table.insert(props, ShopStyle.edge(ShopStyle.INK, 3))
	table.insert(
		props,
		create("Frame")({
			Name = "Page",
			ZIndex = 0,
			Position = UDim2.fromOffset(3, 57),
			Size = UDim2.new(1, -6, 1, -60),
			BackgroundColor3 = ShopStyle.CREAM,
			BorderSizePixel = 0,
			ShopStyle.corner(20),
			ShopStyle.edge(ShopStyle.TURQUOISE, 4),
		})
	)
	table.insert(
		props,
		create("Frame")({
			Name = "Emblem",
			Position = UDim2.fromOffset(12, 7),
			Size = UDim2.fromOffset(44, 40),
			BackgroundColor3 = if icon == "Pass" or icon == "Rewards"
				then ShopStyle.GOLD
				elseif icon == "Locker" then Style.PURPLE
				elseif icon == "Quests" then ShopStyle.TURQUOISE
				else Style.BLUE,
			BorderSizePixel = 0,
			ShopStyle.corner(12),
			Style.buttonShade(),
			ButtonIcon(icon),
		})
	)
	table.insert(
		props,
		ShopStyle.text({
			Name = "Title",
			Position = UDim2.fromOffset(67, 9),
			Size = UDim2.new(1, if icon == "Pass" then -400 else -146, 0, 36),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = Style.WHITE,
			Headline = true,
			Text = title,
		})
	)
	table.insert(
		props,
		ShopStyle.wave(2, 12, 4, ShopStyle.TURQUOISE, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, if icon == "Pass" then -330 else -80, 0, 27),
			Size = UDim2.fromOffset(48, 12),
		})
	)
	table.insert(
		props,
		ShopStyle.button({
			Name = "Close",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -10, 0, 6),
			Size = UDim2.fromOffset(46, 42),
			Color = ShopStyle.RED,
			Radius = 13,
			Activated = onClose,
			ShopStyle.sign("Cross", 20, 6),
		})
	)
	return create("Frame")(props)
end

function MenuWindow.new(props: Props): Instance
	local placement = derive(function(): { size: Vector2, middle: number }
		local area = props.area()
		-- The HUD hides the button column on narrow displays, so the page can use that space.
		local canvas = if area.X < props.largest.X + 2 * (Style.MENU_SIZE.X + 26)
			then area + Vector2.new(2 * (UiScale.WINDOW_SIDES - 14), 0)
			else area
		local size, middle = UiScale.window(canvas, props.largest)
		return { size = size, middle = middle }
	end)
	local message = props.message
	local footer = if message ~= nil then MenuWindow.FOOTER else MenuWindow.PADDING

	local pop = create("UIScale")({ Scale = 1 }) :: UIScale
	Vide.effect(function()
		if props.visible() then
			pop.Scale = POP_SCALE
			TweenService
				:Create(pop, TweenInfo.new(MenuWindow.POP_SECONDS, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
					Scale = 1,
				})
				:Play()
		end
	end)

	return MenuWindow.frame(props.title, props.onClose, {
		Name = props.name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function(): UDim2
			return UDim2.new(0.5, 0, 0, placement().middle)
		end,
		Size = function(): UDim2
			local size = placement().size
			return UDim2.fromOffset(size.X, size.Y)
		end,
		ZIndex = 5,
		Visible = props.visible,
		pop,
		create("Frame")({
			Name = "Body",
			Position = UDim2.fromOffset(MenuWindow.PADDING, MenuWindow.HEADER),
			Size = UDim2.new(1, -2 * MenuWindow.PADDING, 1, -MenuWindow.HEADER - footer),
			BackgroundTransparency = 1,
			props.body,
		}),
		ShopStyle.text({
			Name = "Message",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -8),
			Size = UDim2.new(1, -40, 0, 26),
			TextColor3 = ShopStyle.NAVY,
			Visible = message ~= nil,
			Text = function(): string
				local words = if message ~= nil then message() else ""
				if words ~= "" then
					return words
				end
				if props.title == "Locker" then
					return "Select an item to preview it."
				end
				if props.title == "Battle Pass" then
					return "Select a reward to see how to earn it."
				end
				return ""
			end,
			create("UITextSizeConstraint")({ MaxTextSize = 17 }),
		}),
		props.extras or {},
	})
end

return MenuWindow
