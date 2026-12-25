--!strict

-- The settings: a button on the left of the screen opens a window with three switches (screen shake, music and sound
-- effects), each green "ON" or grey "OFF". A switch works at once and the server saves it for next time. The button
-- only shows once the player's saved switches have arrived, so a switch never shows the wrong way round. Like the Shop
-- and the Locker, it is one of the HUD's menus, of which one is open at a time.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerProfile = require(ReplicatedStorage.Shared.Game.PlayerProfile)
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideCharm = require(ReplicatedStorage.Packages.VideCharm)
local Settings = require(script.Parent.Parent.Settings)
local Style = require(script.Parent.Style)

local create = Vide.create

local ROW_HEIGHT = 52
local SWITCH_WIDTH = 96

local function row(
	order: number,
	label: string,
	on: () -> boolean,
	setting: PlayerProfile.Setting,
	settings: Settings.Settings
): Instance
	return create("Frame")({
		Name = setting,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
		BackgroundTransparency = 1,
		Style.text({
			Name = "Label",
			Position = UDim2.fromOffset(0, 8),
			Size = UDim2.new(1, -SWITCH_WIDTH - 12, 0, ROW_HEIGHT - 16),
			Text = label,
			TextXAlignment = Enum.TextXAlignment.Left,
		}),
		Style.button({
			Name = "Switch",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.fromScale(1, 0.5),
			Size = UDim2.fromOffset(SWITCH_WIDTH, ROW_HEIGHT - 12),
			BackgroundColor3 = function(): Color3
				return if on() then Style.GREEN else Style.GREY
			end,
			Text = function(): string
				return if on() then "ON" else "OFF"
			end,
			Activated = function()
				settings.set(setting, not on())
			end,
		}),
	})
end

export type Parts = {
	button: Instance,
	window: Instance,
}

-- The button and the window, to put on the screen. `menu` is the HUD's open menu ("" for none), and `position` where
-- the button goes (in the HUD's column of buttons on the left). It shows while `leftShows` (see the HUD).
local function SettingsWindow(
	settings: Settings.Settings,
	menu: Vide.Source<string>,
	position: () -> UDim2,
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
		Position = position,
		Size = UDim2.fromOffset(104, 46),
		BackgroundColor3 = Style.BLUE,
		Text = "Settings",
		Visible = function(): boolean
			return ready() and leftShows()
		end,
		Activated = function()
			menu(if open() then "" else "Settings")
		end,
	})

	local window = Style.panel({
		Name = "SettingsWindow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(380, 300),
		ZIndex = 5,
		Radius = 18,
		EdgeThickness = 4,
		Visible = function(): boolean
			return open() and ready()
		end,
		Style.text({
			Name = "Title",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 12),
			Size = UDim2.new(1, -32, 0, 44),
			Comic = true,
			StrokeThickness = 3,
			Text = "Settings",
		}),
		create("Frame")({
			Name = "Switches",
			Position = UDim2.fromOffset(24, 66),
			Size = UDim2.new(1, -48, 0, ROW_HEIGHT * 3),
			BackgroundTransparency = 1,
			create("UIListLayout")({ SortOrder = Enum.SortOrder.LayoutOrder }),
			row(1, "Screen shake", screenShake, "ScreenShake", settings),
			row(2, "Music", music, "Music", settings),
			row(3, "Sound effects", soundEffects, "SoundEffects", settings),
		}),
		Style.button({
			Name = "Close",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -14),
			Size = UDim2.fromOffset(150, 42),
			BackgroundColor3 = Style.RED,
			Text = "Close",
			Activated = function()
				menu("")
			end,
		}),
	})

	return { button = button, window = window }
end

return SettingsWindow
