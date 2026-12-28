--!strict
-- The plaza and the shop use the same three weekly picks. All artwork and prompts
-- are local. Selecting a display only opens the normal item preview.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Calendar = require(ReplicatedStorage.Shared.Game.Calendar)
local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Cosmetics = require(ReplicatedStorage.Shared.Game.Cosmetics)
local Config = require(ReplicatedStorage.Shared.Config)
local HudText = require(ReplicatedStorage.Shared.Game.HudText)
local GloveRig = require(script.Parent.Parent.Punch.GloveRig)
local ItemScenes = require(script.Parent.Shop.ItemScenes)
local ShopStyle = require(script.Parent.Shop.ShopStyle)
local Clock = require(script.Parent.Clock)
local TAG = "WeeklyShowcase"
local create = Vide.create

local function picture(anchor: BasePart, item: Catalogue.Item)
	if not item.glove and not item.spring then
		local display = create("BillboardGui")({
			Name = "ShopArt",
			Adornee = anchor,
			Size = UDim2.fromScale(4.6, 4.6),
			MaxDistance = 100,
			LightInfluence = 0,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			ItemScenes.still(item),
		}) :: BillboardGui
		display.Parent = anchor
		Vide.cleanup(function()
			display:Destroy()
		end)
		return
	end
	local model = Instance.new("Model")
	model.Name = "ShopSample"
	model.Parent = anchor
	local upright = anchor.CFrame * CFrame.Angles(math.pi / 2, 0, 0)
	if item.glove then
		GloveRig.glove(model, item.glove).place(upright, 1.3)
	elseif item.spring then
		GloveRig.spring(model, item.spring, true).place(upright * CFrame.new(0, 0, 1.48), 2.96, 1.55)
		for _, height in { -1.51, 1.51 } do
			local cap = Instance.new("Part")
			cap.Name = "SpringPlate"
			cap.Shape = Enum.PartType.Cylinder
			cap.Size = Vector3.new(0.16, 2.1, 2.1)
			cap.CFrame = anchor.CFrame * CFrame.new(0, height, 0) * CFrame.Angles(0, 0, math.pi / 2)
			cap.Material = Enum.Material.Metal
			cap.Color = ShopStyle.NAVY
			cap.Anchored = true
			cap.CanCollide = false
			cap.CanTouch = false
			cap.CanQuery = false
			cap.Parent = model
		end
	end
	model.WorldPivot = anchor.CFrame
	local home = anchor.CFrame
	local elapsed = 0
	Vide.cleanup(RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		if elapsed < 1 / 30 then
			return
		end
		elapsed = 0
		local camera = Workspace.CurrentCamera
		if not camera or (camera.CFrame.Position - home.Position).Magnitude > 95 then
			return
		end
		local t = os.clock()
		model:PivotTo(home * CFrame.new(0, 0.14 * math.sin(1.9 * t), 0) * CFrame.Angles(0, 0.58 * math.sin(t), -0.15))
	end))
	Vide.cleanup(function()
		model:Destroy()
	end)
end

local function show(slot: Instance, item: Catalogue.Item, enabled: () -> boolean, open: (string) -> ())
	local anchor = slot:FindFirstChild("Display")
	local plaque = slot:FindFirstChild("Plaque")
	if not (anchor and anchor:IsA("BasePart") and plaque and plaque:IsA("BasePart")) then
		return
	end
	picture(anchor, item)
	local price = Catalogue.price(item)
	local label = create("SurfaceGui")({
		Name = "ItemInfo",
		Face = Enum.NormalId.Back,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 60,
		LightInfluence = 0,
		MaxDistance = 100,
		ShopStyle.text({
			Name = "ItemName",
			Position = UDim2.fromScale(0.04, 0.04),
			Size = UDim2.fromScale(0.92, 0.5),
			TextColor3 = ShopStyle.WHITE,
			Text = item.name,
		}),
		ShopStyle.text({
			Name = "Price",
			Position = UDim2.fromScale(0.04, 0.56),
			Size = UDim2.fromScale(0.92, 0.35),
			TextColor3 = ShopStyle.GOLD,
			Text = if price then HudText.number(price) .. " coins" else item.rarity,
		}),
	}) :: SurfaceGui
	label.Parent = plaque
	local prompt = create("ProximityPrompt")({
		Name = "Inspect",
		ActionText = "Preview",
		ObjectText = item.name,
		MaxActivationDistance = 7,
		RequiresLineOfSight = false,
		ClickablePrompt = true,
		Exclusivity = Enum.ProximityPromptExclusivity.OneGlobally,
		UIOffset = Vector2.new(0, -72),
		Enabled = enabled,
		Triggered = function()
			if Vide.untrack(enabled) then
				open(item.id)
			end
		end,
	}) :: ProximityPrompt
	prompt.Parent = anchor
	Vide.cleanup(function()
		label:Destroy()
		prompt:Destroy()
	end)
end

local function WeeklyShowcase(enabled: () -> boolean, open: (string) -> ())
	local current = Vide.source(nil :: Instance?)
	local function added(o: Instance)
		if o:IsDescendantOf(Workspace) then
			current(o)
		end
	end
	Vide.cleanup(CollectionService:GetInstanceAddedSignal(TAG):Connect(added))
	Vide.cleanup(CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(o: Instance)
		if Vide.untrack(current) == o then
			current(nil)
		end
	end))
	for _, o in CollectionService:GetTagged(TAG) do
		added(o)
	end
	local timeNow = Clock.ticking(function()
		return current() ~= nil
	end)
	local week = Vide.derive(function()
		return Calendar.weekOf(timeNow())
	end)
	Vide.effect(function()
		local stand = current()
		if not stand then
			return
		end
		local picks = Cosmetics.featured(week(), Config.shop.featuredCount)
		-- Prompts bind their own enabled state. Give the displays a lifetime scoped to this week and streamed stand.
		local dispose = Vide.root(function()
			for i, item in picks do
				local slot = stand:FindFirstChild("Pick" .. i)
				if slot then
					show(slot, item, enabled, open)
				end
			end
		end)
		Vide.cleanup(dispose)
	end)
end
return WeeklyShowcase
