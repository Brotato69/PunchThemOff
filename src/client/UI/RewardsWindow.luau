--!strict

-- What the Rewards button opens: a small window with a big button for the Battle Pass and one for the Quests, each with a
-- red dot when there is something new. It only leads to those two windows.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local ButtonIcon = require(script.Parent.ButtonIcon)
local MenuWindow = require(script.Parent.MenuWindow)
local ShopStyle = require(script.Parent.Shop.ShopStyle)

local create = Vide.create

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
		Size = UDim2.new(1, -8, 0, 76),
		Color = color,
		Activated = activated,
		ButtonIcon(icon),
		ShopStyle.text({
			Name = "Title",
			Position = UDim2.fromOffset(48, 5),
			Size = UDim2.new(1, -83, 0, 27),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = ShopStyle.NAVY,
			Text = name,
			Headline = true,
		}),
		ShopStyle.text({
			Position = UDim2.fromOffset(48, 35),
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
		largest = Vector2.new(510, 320),
		onClose = props.onClose,
		message = function(): string
			return ""
		end,
		body = {
			ShopStyle.scroller({
				Name = "RewardChoices",
				Size = UDim2.new(1, ShopStyle.SCROLL_BAR, 1, 0),
				create("UIListLayout")({
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, 12),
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
