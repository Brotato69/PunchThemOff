--!strict

-- What the Rewards button opens: a small window with a big button for the Battle Pass and one for the Quests, each with a
-- red dot when there is something new. It only leads to those two windows.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local ButtonIcon = require(script.Parent.ButtonIcon)
local MenuWindow = require(script.Parent.MenuWindow)
local ShopStyle = require(script.Parent.Shop.ShopStyle)

local create = Vide.create

-- How wide the window is, how tall each button, and the room between them, in pixels. The window is as tall as its two
-- buttons.
local WIDTH = 510
local CHOICE = 76
local GAP = 12
local HEIGHT = MenuWindow.HEADER + 2 * CHOICE + GAP + 2 * ShopStyle.SCROLL_MARGIN + MenuWindow.PADDING

export type Props = {
	visible: () -> boolean,
	-- The size of the screen in the HUD's units (see UiScale.window).
	area: () -> Vector2,
	-- Whether the player reached a Battle Pass tier they have not looked at, and whether a weekly box waits to be opened.
	passNews: () -> boolean,
	boxWaiting: () -> boolean,
	openPass: () -> (),
	openQuests: () -> (),
	onClose: () -> (),
}

local function choice(
	order: number,
	name: string,
	icon: string,
	words: string,
	color: Color3,
	new: () -> boolean,
	activated: () -> ()
): Instance
	return ShopStyle.button({
		Name = icon,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, CHOICE),
		Color = color,
		Activated = activated,
		ButtonIcon(icon),
		ShopStyle.text({
			Name = "Title",
			Position = UDim2.fromOffset(48, 9),
			Size = UDim2.new(1, -83, 0, 27),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = ShopStyle.NAVY,
			Text = name,
			Headline = true,
		}),
		ShopStyle.text({
			Position = UDim2.fromOffset(48, 38),
			Size = UDim2.new(1, -83, 0, 25),
			TextColor3 = ShopStyle.NAVY,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = words,
		}),
		ShopStyle.dot({ Position = UDim2.new(1, -10, 0, 10), Visible = new }),
	})
end

local function RewardsWindow(props: Props): Instance
	return MenuWindow.new({
		name = "RewardsWindow",
		title = "Rewards",
		visible = props.visible,
		area = props.area,
		largest = Vector2.new(WIDTH, HEIGHT),
		onClose = props.onClose,
		body = {
			ShopStyle.scroller({
				Name = "RewardChoices",
				Size = UDim2.new(1, ShopStyle.SCROLL_BAR, 1, 0),
				create("UIListLayout")({
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, GAP),
				}),
				choice(1, "Battle Pass", "Pass", "Season rewards", ShopStyle.GOLD, props.passNews, props.openPass),
				choice(
					2,
					"Quests",
					"Quests",
					"Daily and weekly goals",
					ShopStyle.TURQUOISE,
					props.boxWaiting,
					props.openQuests
				),
			}),
		},
	})
end

return RewardsWindow
