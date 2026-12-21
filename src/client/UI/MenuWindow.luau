--!strict

-- What the lobby's menu windows (the Shop and the Locker) share: a panel in the middle of the room below the banner, as
-- big as the screen allows up to a size of its own (see UiScale.window), that pops in when it opens; its title and a
-- red Close button at the top; and a line at the bottom for short messages, which go away by themselves.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local UiScale = require(ReplicatedStorage.Shared.Game.UiScale)
local Vide = require(ReplicatedStorage.Packages.Vide)
local Style = require(script.Parent.Style)

local create = Vide.create
local source = Vide.source
local derive = Vide.derive

local MenuWindow = {}

-- The room for the title at the top and for the message line at the bottom, and the space along the sides, in pixels.
MenuWindow.HEADER = 60
MenuWindow.FOOTER = 40
MenuWindow.PADDING = 16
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
	-- The words on the message line ("" for none).
	message: () -> string,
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

function MenuWindow.new(props: Props): Instance
	local placement = derive(function(): { size: Vector2, middle: number }
		local size, middle = UiScale.window(props.area(), props.largest)
		return { size = size, middle = middle }
	end)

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

	return Style.panel({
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
		Radius = 18,
		EdgeThickness = 4,
		Visible = props.visible,
		pop,
		Style.text({
			Name = "Title",
			Position = UDim2.fromOffset(20, 10),
			Size = UDim2.new(0.5, 0, 0, 42),
			TextXAlignment = Enum.TextXAlignment.Left,
			Comic = true,
			StrokeThickness = 3,
			Text = props.title,
		}),
		Style.button({
			Name = "Close",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -12, 0, 10),
			Size = UDim2.fromOffset(48, 42),
			BackgroundColor3 = Style.RED,
			Text = "X",
			Activated = props.onClose,
		}),
		create("Frame")({
			Name = "Body",
			Position = UDim2.fromOffset(MenuWindow.PADDING, MenuWindow.HEADER),
			Size = UDim2.new(1, -2 * MenuWindow.PADDING, 1, -MenuWindow.HEADER - MenuWindow.FOOTER),
			BackgroundTransparency = 1,
			props.body,
		}),
		Style.text({
			Name = "Message",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -8),
			Size = UDim2.new(1, -40, 0, 26),
			StrokeThickness = 1.5,
			TextColor3 = Style.YELLOW,
			Text = props.message,
		}),
		props.extras or {},
	})
end

return MenuWindow
