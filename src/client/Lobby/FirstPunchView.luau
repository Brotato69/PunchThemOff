--!strict
-- Per-player hint only; no client-supplied completion or coins.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Role = require(ReplicatedStorage.Shared.Game.Role)
local Rules = require(ReplicatedStorage.Shared.Game.FirstPunchRules)
local Sync = require(script.Parent.Parent.Sync)
local Splashes = require(script.Parent.Parent.Fx.Splashes)
local FirstPunchView = {}
local function text(parent: Instance, name: string, size: UDim2, position: UDim2, words: string): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Size = size
	label.Position = position
	label.BackgroundTransparency = 1
	label.Text = words
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextStrokeTransparency = 0.35
	label.Parent = parent
	return label
end
function FirstPunchView.start(personal: Sync.Personal, role: () -> Role.Role)
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	local prompt = Instance.new("ScreenGui")
	prompt.Name = "FirstPunchPrompt"
	prompt.DisplayOrder = 3
	prompt.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	prompt.Enabled = false
	prompt.ResetOnSpawn = false
	prompt.Parent = playerGui
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundColor3 = Color3.fromRGB(35, 32, 49)
	frame.Parent = prompt
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = frame
	text(frame, "Title", UDim2.fromScale(1, 0.56), UDim2.fromScale(0, 0), "PUNCH ME!")
	local hint = text(frame, "InputHint", UDim2.fromScale(1, 0.36), UDim2.fromScale(0, 0.57), "Click / F")
	local arrow = Instance.new("Model")
	arrow.Name = "FirstPunchArrow"
	for i = -1, 1 do
		local line = Instance.new("Part")
		line.Name = "Arrow"
		line.Size = Vector3.new(0.42, 0.055, if i == 0 then 2.85 else 1.65)
		line.CFrame = CFrame.new(i * 0.52, 0, if i == 0 then 0 else -0.97) * CFrame.Angles(0, i * math.pi / 4, 0)
		line.Anchored = true
		line.CanCollide = false
		line.CanTouch = false
		line.CanQuery = false
		line.CastShadow = false
		line.Color = Color3.fromRGB(255, 215, 30)
		line.Material = Enum.Material.Neon
		line.Parent = arrow
	end
	arrow.WorldPivot = CFrame.identity
	local target: BasePart? = nil
	RunService.PreRender:Connect(function()
		local camera = Workspace.CurrentCamera
		if not target or not camera then
			prompt.Enabled = false
			return
		end
		local point, visible = camera:WorldToViewportPoint(target.Position)
		prompt.Enabled = visible
		local size = camera.ViewportSize
		local small = size.Y < 460
		local dx = if small then 96 else 122
		local x = point.X + (if point.X + dx + 90 < size.X then dx else -dx)
		frame.Size = if small then UDim2.fromOffset(126, 46) else UDim2.fromOffset(168, 59)
		frame.Position = UDim2.fromOffset(
			math.clamp(x, 85, math.max(85, size.X - 85)),
			math.clamp(point.Y + 30, 94, math.max(94, size.Y - 35))
		)
	end)
	local toast = Instance.new("ScreenGui")
	toast.Name = "FirstPunchReward"
	toast.ResetOnSpawn = false
	toast.Enabled = false
	toast.Parent = playerGui
	local title = text(toast, "RewardText", UDim2.fromOffset(260, 50), UDim2.new(0.5, -130, 0.59, 0), "FIRST PUNCH!")
	title.BackgroundTransparency = 0.12
	title.BackgroundColor3 = Color3.fromRGB(35, 32, 49)
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0, 12)
	round.Parent = title
	local framed = false
	local firstSeen = math.huge
	local wasDone: boolean? = nil
	local hideAt = 0
	local last = 0
	local lastDummy: Instance? = nil
	local lastSplash: number? = nil
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now - last < 0.08 then
			return
		end
		last = now
		local bay = Workspace:FindFirstChild("GloveBay")
		local pier = if bay then bay:FindFirstChild("ArrivalPier") else nil
		local anchor = if pier then pier:FindFirstChild("PromptAnchor") else nil
		local arrowAnchor = if pier then pier:FindFirstChild("ArrowAnchor") else nil
		local zone = if pier then pier:FindFirstChild("HintZone") else nil
		local dummy = if pier then pier:FindFirstChild("FirstPunchDummy") else nil
		if dummy ~= lastDummy then
			lastDummy = dummy
			lastSplash = nil
		end
		if dummy then
			local serial = dummy:GetAttribute("SplashSerial")
			local at = dummy:GetAttribute("SplashAt")
			if typeof(serial) == "number" then
				if lastSplash ~= nil and serial ~= lastSplash and typeof(at) == "Vector3" then
					Splashes.practice(at)
				end
				lastSplash = serial
			end
		end
		local view = personal.profile()
		local lobbyRole = role() == Role.Lobby or role() == Role.Sidelined
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		local inside = zone ~= nil
			and zone:IsA("BasePart")
			and root ~= nil
			and root:IsA("BasePart")
			and Rules.inside(zone.CFrame, zone.Size, root.Position)
		-- Set the initial heading once. The normal camera and player controls stay active.
		local camera = Workspace.CurrentCamera
		if inside then
			firstSeen = math.min(firstSeen, now)
		end
		if
			not framed
			and now - firstSeen > 0.35
			and now - firstSeen < 1.6
			and camera
			and inside
			and root
			and root:IsA("BasePart")
			and lobbyRole
			and camera.CameraType == Enum.CameraType.Custom
		then
			framed = true
			local center = root.Position + Vector3.yAxis * 1.6
			camera.CFrame = CFrame.lookAt(center + Vector3.new(-2, 4, 12), center)
		end
		local show = playerGui:GetAttribute("MenuVisible") ~= true
			and view ~= nil
			and not view.tutorialDone
			and lobbyRole
			and inside
			and dummy ~= nil
		target = if show
				and dummy
				and dummy:GetAttribute("Ready") == true
				and anchor
				and anchor:IsA("BasePart")
			then anchor
			else nil
		if show and arrowAnchor and arrowAnchor:IsA("BasePart") then
			if not arrow.Parent then
				arrow:PivotTo(arrowAnchor.CFrame + Vector3.yAxis * 0.08)
				arrow.Parent = Workspace
			end
		else
			arrow.Parent = nil
		end
		local input = UserInputService.PreferredInput
		hint.Text = if input == Enum.PreferredInput.Touch
			then "Tap PUNCH"
			elseif input == Enum.PreferredInput.Gamepad then "X / RT"
			else "Click / F"
		if view then
			if wasDone == false and view.tutorialDone and bay and lobbyRole then
				title.Text = if Rules.REWARD > 0 then "FIRST PUNCH!  +" .. Rules.REWARD .. " coins" else "FIRST PUNCH!"
				hideAt = now + 2.6
			end
			wasDone = view.tutorialDone
		end
		toast.Enabled = playerGui:GetAttribute("MenuVisible") ~= true and lobbyRole and now < hideAt
	end)
end
return FirstPunchView
