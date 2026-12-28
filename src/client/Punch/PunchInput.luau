--!strict

-- The punch button on every device, through Roblox's Input Action System: left mouse button or F on PC, X or the right
-- trigger on a controller, and a big round button next to the jump button on a touch screen. The touch button only
-- shows when the player is using touch, and goes away together with Roblox's own touch buttons (the HUD does that while a
-- lobby window is open).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Vide = require(ReplicatedStorage.Packages.Vide)

local Style = require(script.Parent.Parent.UI.Style)
local create = Vide.create
local source = Vide.source

local PunchInput = {}

local BUTTON_COLOR = Color3.fromRGB(232, 64, 52)

-- How much bigger than the jump button the punch button is, and the gap between them, in pixels.
local SIZE_FACTOR = 1.15
local GAP = 12
-- Where the button goes if Roblox's jump button cannot be found (its own default spot on a phone).
local FALLBACK_SIZE = 90
local FALLBACK_POSITION = UDim2.new(1, -200, 1, -110)

local KEYS: { Enum.KeyCode } = {
	Enum.KeyCode.MouseLeftButton,
	Enum.KeyCode.F,
	Enum.KeyCode.ButtonX,
	Enum.KeyCode.ButtonR2,
}

export type PunchInput = {
	action: InputAction,
	destroy: () -> (),
}

local function isTouch(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch and GuiService.TouchControlsEnabled
end

-- Roblox's own jump button on a touch screen, if it is there.
local function findJumpButton(playerGui: PlayerGui): GuiObject?
	local touchGui = playerGui:FindFirstChild("TouchGui")
	local frame = if touchGui ~= nil then touchGui:FindFirstChild("TouchControlFrame") else nil
	local jump = if frame ~= nil then frame:FindFirstChild("JumpButton") else nil
	return if jump ~= nil and jump:IsA("GuiObject") then jump else nil
end

-- Calls `onPressed` every time the player presses punch, on any device.
function PunchInput.start(onPressed: () -> ()): PunchInput
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui

	local context = Instance.new("InputContext")
	context.Name = "PunchContext"
	local action = Instance.new("InputAction")
	action.Name = "Punch"
	action.Parent = context
	for _, key in KEYS do
		local binding = Instance.new("InputBinding")
		binding.Name = key.Name
		binding.KeyCode = key
		binding.Parent = action
	end

	local showButton = source(isTouch())
	local buttonSize = source(FALLBACK_SIZE)
	local buttonPosition = source(FALLBACK_POSITION)

	-- Puts the punch button just left of the jump button, a little bigger, with their bottoms lined up.
	local function placeButton()
		local jump = findJumpButton(playerGui)
		if jump == nil or jump.AbsoluteSize.X <= 0 then
			buttonSize(FALLBACK_SIZE)
			buttonPosition(FALLBACK_POSITION)
			return
		end
		local touchGui = jump:FindFirstAncestorWhichIsA("ScreenGui")
		local topInset = if touchGui ~= nil and not touchGui.IgnoreGuiInset then GuiService:GetGuiInset().Y else 0
		local size = math.floor(jump.AbsoluteSize.X * SIZE_FACTOR)
		local left = jump.AbsolutePosition.X - GAP - size
		local bottom = jump.AbsolutePosition.Y + topInset + jump.AbsoluteSize.Y
		buttonSize(size)
		buttonPosition(UDim2.fromOffset(left, bottom - size))
	end

	local button: TextButton? = nil
	local unmount = Vide.mount(function()
		local made = Style.button({
			Name = "PunchButton",
			AnchorPoint = Vector2.zero,
			Position = buttonPosition,
			Size = function(): UDim2
				return UDim2.fromOffset(buttonSize(), buttonSize())
			end,
			BackgroundColor3 = BUTTON_COLOR,
			Text = "PUNCH",
			Round = true,
		}) :: TextButton
		button = made
		return create("ScreenGui")({
			Name = "PunchGui",
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			Enabled = showButton,
			made,
		})
	end, playerGui)

	local touchBinding = Instance.new("InputBinding")
	touchBinding.Name = "TouchButton"
	assert(button ~= nil, "the punch button was built")
	touchBinding.UIButton = button
	touchBinding.Parent = action

	context.Parent = ReplicatedStorage
	local pressed = action.Pressed:Connect(onPressed)

	-- Roblox can finish moving the jump control after the viewport change has fired.
	local watched: GuiObject? = nil
	local layoutConnections: { RBXScriptConnection } = {}
	local function watchJump(jump: GuiObject?)
		if watched == jump then
			return
		end
		for _, connection in layoutConnections do
			connection:Disconnect()
		end
		table.clear(layoutConnections)
		watched = jump
		if jump then
			for _, property in { "AbsolutePosition", "AbsoluteSize" } do
				table.insert(layoutConnections, jump:GetPropertyChangedSignal(property):Connect(placeButton))
			end
		end
	end
	local function refresh()
		showButton(isTouch())
		watchJump(if isTouch() then findJumpButton(playerGui) else nil)
		if isTouch() then
			placeButton()
		end
	end
	local inputChanged = UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)
	local controlsChanged = GuiService:GetPropertyChangedSignal("TouchControlsEnabled"):Connect(refresh)
	-- Roblox builds (and resizes) its touch controls after the game starts, so keep checking where the jump button is.
	local guiChanged = playerGui.DescendantAdded:Connect(function(descendant: Instance)
		if descendant.Name == "JumpButton" then
			task.defer(refresh)
		end
	end)
	local camera = workspace.CurrentCamera
	local resized = if camera ~= nil
		then camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			task.defer(refresh)
		end)
		else nil
	refresh()

	return {
		action = action,
		destroy = function()
			pressed:Disconnect()
			inputChanged:Disconnect()
			controlsChanged:Disconnect()
			guiChanged:Disconnect()
			watchJump(nil)
			if resized ~= nil then
				resized:Disconnect()
			end
			unmount()
			context:Destroy()
		end,
	}
end

return PunchInput
