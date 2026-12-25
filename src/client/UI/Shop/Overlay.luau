--!strict

-- A small window over the shop: the chosen item, or the question before an expensive purchase. The shop behind it is
-- dimmed and cannot be pressed; pressing it closes the small window. A controller's selection starts on one of the small
-- window's buttons, stays inside it, and goes back to where it was when it closes.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Vide = require(ReplicatedStorage.Packages.Vide)
local ShopStyle = require(script.Parent.ShopStyle)

local create = Vide.create

-- It pops in: it starts this much smaller and grows to its size in this many seconds.
local POP_SCALE = 0.9
local POP_SECONDS = 0.16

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
		SelectionGroup = true,
		SelectionBehaviorUp = Enum.SelectionBehavior.Stop,
		SelectionBehaviorDown = Enum.SelectionBehavior.Stop,
		SelectionBehaviorLeft = Enum.SelectionBehavior.Stop,
		SelectionBehaviorRight = Enum.SelectionBehavior.Stop,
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

	-- A controller's selection moves in, and goes back once the small window has gone.
	local before = GuiService.SelectedObject
	if before ~= nil then
		local moving = task.defer(function()
			local first = box:FindFirstChild(props.first, true)
			if first ~= nil and first:IsA("GuiObject") then
				GuiService.SelectedObject = first
			end
		end)
		Vide.cleanup(function()
			if coroutine.status(moving) == "suspended" then
				task.cancel(moving)
			end
			GuiService.SelectedObject = if before:IsDescendantOf(game) then before else nil
		end)
	end

	return create("TextButton")({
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
	})
end

return Overlay
