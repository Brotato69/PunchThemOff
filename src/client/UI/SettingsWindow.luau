--!strict

-- The settings: a small button with a gear opens a window with three switches (screen shake, music and sound effects),
-- each green "ON" or grey "OFF". A switch works at once and the server saves it for next time. The button only shows once
-- the player's saved switches have arrived, so a switch never shows the wrong way round. Like the Shop and the Locker, it
-- is one of the HUD's menus, of which one is open at a time; it can also be opened during a fight.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerProfile = require(ReplicatedStorage.Shared.Game.PlayerProfile)
local UiScale = require(ReplicatedStorage.Shared.Game.UiScale)
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideCharm = require(ReplicatedStorage.Packages.VideCharm)
local Settings = require(script.Parent.Parent.Settings)
local Style = require(script.Parent.Style)
local MenuWindow = require(script.Parent.MenuWindow)
local ShopStyle = require(script.Parent.Shop.ShopStyle)

local create = Vide.create

local SIZE = Vector2.new(426, 302)
local ROW_HEIGHT = 62
local SWITCH_WIDTH = 96

local function row(
	order: number,
	label: string,
	on: () -> boolean,
	setting: PlayerProfile.Setting,
	settings: Settings.Settings
): Instance
	return MenuWindow.card({
		Name = setting,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
		ShopStyle.text({
			Name = "Label",
			Position = UDim2.fromOffset(16, 18),
			Size = UDim2.new(1, -SWITCH_WIDTH - 46, 0, 26),
			Text = label,
			TextXAlignment = Enum.TextXAlignment.Left,
		}),
		ShopStyle.button({
			Name = "Switch",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -12, 0.5, 0),
			Size = UDim2.fromOffset(SWITCH_WIDTH, 40),
			Radius = 20,
			Color = function(): Color3
				return if on() then ShopStyle.GREEN else ShopStyle.SOFT
			end,
			Activated = function()
				settings.set(setting, not on())
			end,
			create("Frame")({
				Name = "Thumb",
				Size = UDim2.fromOffset(26, 26),
				BorderSizePixel = 0,
				BackgroundColor3 = Style.WHITE,
				Position = function(): UDim2
					return if on() then UDim2.new(1, -31, 0, 5) else UDim2.fromOffset(5, 5)
				end,
				ShopStyle.corner(14),
				ShopStyle.shadow(3),
			}),
			ShopStyle.text({
				Name = "State",
				Position = function(): UDim2
					return UDim2.fromOffset(if on() then 6 else 32, 8)
				end,
				Size = UDim2.fromOffset(58, 20),
				TextColor3 = Style.WHITE,
				Text = function(): string
					return if on() then "ON" else "OFF"
				end,
			}),
		}),
	})
end

export type Parts = {
	button: Instance,
	window: Instance,
}

-- The button and the window, to put on the screen. `menu` is the HUD's open menu ("" for none), and `area` the size of
-- the screen in the HUD's units: the window stands below the banner, like the others. `position` is where the button goes,
-- and `size` how big it is. It shows while `leftShows` (see the HUD).
local function SettingsWindow(
	settings: Settings.Settings,
	menu: Vide.Source<string>,
	area: () -> Vector2,
	position: () -> UDim2,
	size: () -> number,
	leftShows: () -> boolean
): Parts
	local function open(): boolean
		return menu() == "Settings"
	end
	local ready = VideCharm.useAtom(settings.ready)
	local screenShake = VideCharm.useAtom(settings.screenShake)
	local music = VideCharm.useAtom(settings.music)
	local soundEffects = VideCharm.useAtom(settings.soundEffects)

	local button = Style.button({
		Name = "SettingsButton",
		Icon = "Settings",
		Selected = open,
		Position = position,
		Size = function(): UDim2
			return UDim2.fromOffset(size(), size())
		end,
		BackgroundColor3 = Color3.fromRGB(47, 159, 255),
		Text = "",
		Visible = function(): boolean
			return ready() and leftShows()
		end,
		Activated = function()
			menu(if open() then "" else "Settings")
		end,
	})

	local window = MenuWindow.frame("Settings", function()
		menu("")
	end, {
		Name = "SettingsWindow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function(): UDim2
			local _, middle = UiScale.window(area(), SIZE)
			return UDim2.new(0.5, 0, 0, middle)
		end,
		Size = UDim2.fromOffset(SIZE.X, SIZE.Y),
		ZIndex = 5,
		Visible = function()
			return open() and ready()
		end,
		create("Frame")({
			Name = "Switches",
			Position = UDim2.fromOffset(18, 76),
			Size = UDim2.new(1, -36, 0, 210),
			BackgroundTransparency = 1,
			create("UIListLayout")({ SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 11) }),
			row(1, "Screen shake", screenShake, "ScreenShake", settings),
			row(2, "Music", music, "Music", settings),
			row(3, "Sound effects", soundEffects, "SoundEffects", settings),
		}),
	})

	return { button = button, window = window }
end

return SettingsWindow
