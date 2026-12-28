--!strict

-- A small window over the shop: the chosen item, the filter, or the question before an expensive purchase. The shop
-- behind it is dimmed and cannot be pressed; pressing it closes the small window. It takes no presses until the player
-- has paused for a moment, so a double press on what opened it does not press something in it as well. A controller's
-- selection starts on one of the small window's buttons, stays inside it, and goes back to where it was when it closes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Vide = require(ReplicatedStorage.Packages.Vide)
local Focus = require(script.Parent.Parent.Focus)
local ShopStyle = require(script.Parent.ShopStyle)

local create = Vide.create

-- It pops in: it starts this much smaller and grows to its size in this many seconds.
local POP_SCALE = 0.9
local POP_SECONDS = 0.16
-- How long the player must have pressed nothing before it takes presses, in seconds. Its buttons can lie where the player
-- just pressed: the rest of a double press would buy an expensive item without the question being read, or close the small
-- window again at once.
local SETTLE_SECONDS = 0.4

export type Props = {
	name: string,
	-- Its size, and how round the shop's window behind it is.
	size: () -> Vector2,
	-- Which of two lies on top.
	layer: number,
	onCancel: () -> (),
	-- The name of the button a controller's selection starts on.
	first: string,
	content: { Instance },
}

-- For use inside a Vide component that only exists while the small window is open.
local function Overlay(props: Props): Instance
	local pop = create("UIScale")({ Scale = POP_SCALE }) :: UIScale
	TweenService:Create(pop, TweenInfo.new(POP_SECONDS, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
	local box = create("Frame")({
		Name = "Box",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = function(): UDim2
			local size = props.size()
			return UDim2.fromOffset(size.X, size.Y)
		end,
		BackgroundColor3 = ShopStyle.CARD,
		BorderSizePixel = 0,
		Focus.INSIDE,
		pop :: Instance,
		ShopStyle.corner(20),
		ShopStyle.edge(ShopStyle.EDGE, 3),
		ShopStyle.shadow(24),
		-- A press on the box itself would go through to the button behind it that closes it (in Roblox only a button stops
		-- a press), so an unseen button under everything takes it.
		create("TextButton")({
			Name = "Catcher",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Selectable = false,
			Text = "",
			ZIndex = 0,
		}),
		props.content :: any,
	}) :: Frame
	-- Until then an unseen button over everything takes the presses. (A controller's selection starts on a button that buys
	-- nothing.)
	local shield: Instance
	local presses = 0
	local function settle()
		presses += 1
		local mine = presses
		task.delay(SETTLE_SECONDS, function()
			if presses == mine then
				shield:Destroy()
			end
		end)
	end
	shield = create("TextButton")({
		Name = "Shield",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Selectable = false,
		Text = "",
		ZIndex = 2,
		Activated = settle,
	})
	settle()

	local shade = create("TextButton")({
		Name = props.name,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = ShopStyle.INK,
		BackgroundTransparency = 0.42,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Selectable = false,
		Text = "",
		ZIndex = props.layer,
		Activated = props.onCancel,
		ShopStyle.corner(ShopStyle.WINDOW_ROUND),
		box,
		shield,
	})
	Focus.visit(shade, props.first)
	return shade
end

return Overlay
