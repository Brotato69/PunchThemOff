--!strict

-- Shows which tiles are about to fall. On this screen, a tile the server has marked (TileSchedule.FALLS_AT_ATTRIBUTE)
-- gets a white outline, flashes between red and yellow and shakes, faster and harder as its drop comes closer (bright
-- enough to stand out on the coral rim as well as the sandy middle), and the section creaks; once it has dropped
-- (TileSchedule.DROPPED_ATTRIBUTE) the creak stops, it rumbles, and it sinks into the water and fades away. Only the
-- look and the sound happen here: the server decides when a tile stops holding anyone up.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local TileSchedule = require(ReplicatedStorage.Shared.Game.TileSchedule)
local Sfx = require(script.Parent.Parent.Audio.Sfx)

local TileWarnings = {}

-- A warned tile flashes between these two colours.
local WARNING_DARK = Color3.fromRGB(200, 24, 24)
local WARNING_LIGHT = Color3.fromRGB(255, 236, 140)
local OUTLINE_COLOR = Color3.fromRGB(255, 255, 255)
-- How often a warned tile flashes, per second, at the start and at the end of its warning.
local FLASH_START = 2
local FLASH_END = 7
-- How far it shakes sideways at the start and at the end of its warning, in studs. Only sideways, so whoever stands
-- on it keeps their footing until it drops.
local SHAKE_START = 0.04
local SHAKE_END = 0.18
-- How far a dropped tile sinks while it fades away, in studs.
local SINK_DEPTH = 14
-- The tiles of a section drop at the same moment; one rumble is enough for drops this close together, in seconds.
local DROP_SOUND_GAP = 0.3

-- A part of a tile as it was before the warning.
type Look = {
	part: BasePart,
	cframe: CFrame,
	color: Color3,
}

type Warning = {
	looks: { Look },
	-- Server time when the tile drops.
	fallsAt: number,
	outline: Highlight,
}

local function looksOf(model: Model): { Look }
	local looks: { Look } = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			table.insert(looks, { part = descendant, cframe = descendant.CFrame, color = descendant.Color })
		end
	end
	return looks
end

local function restore(looks: { Look })
	for _, look in looks do
		look.part.CFrame = look.cframe
		look.part.Color = look.color
	end
end

-- A white outline around the whole tile, drawn only where the tile can be seen.
local function outline(model: Model): Highlight
	local highlight = Instance.new("Highlight")
	highlight.Name = "FallWarning"
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.FillTransparency = 1
	highlight.OutlineColor = OUTLINE_COLOR
	highlight.OutlineTransparency = 0
	highlight.Adornee = model
	highlight.Parent = model
	return highlight
end

local function sink(looks: { Look })
	local info = TweenInfo.new(Config.tiles.fallSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	for _, look in looks do
		TweenService:Create(look.part, info, {
			CFrame = look.cframe - Vector3.new(0, SINK_DEPTH, 0),
			Transparency = 1,
		}):Play()
	end
end

function TileWarnings.start()
	local warnings: { [Model]: Warning } = {}
	-- The creak of each warned section (its tiles share the moment they fall), to stop when it drops.
	local creaks: { [number]: Sfx.Stop } = {}
	local lastRumble = -math.huge

	local function stopCreak(fallsAt: number)
		local stop = creaks[fallsAt]
		if stop ~= nil then
			creaks[fallsAt] = nil
			stop()
		end
	end

	-- Brings a tile's look up to date with what the server says about it. `quiet`: the first look at a tile, when it
	-- may have dropped or started warning long ago, so it makes no sound.
	local function update(model: Model, quiet: boolean)
		local fallsAt = model:GetAttribute(TileSchedule.FALLS_AT_ATTRIBUTE)
		local dropped = model:GetAttribute(TileSchedule.DROPPED_ATTRIBUTE)
		local warning = warnings[model]
		if dropped ~= nil then
			warnings[model] = nil
			local looks = if warning ~= nil then warning.looks else looksOf(model)
			if warning ~= nil then
				warning.outline:Destroy()
				stopCreak(warning.fallsAt)
			end
			restore(looks)
			sink(looks)
			local now = os.clock()
			if not quiet and now - lastRumble >= DROP_SOUND_GAP then
				lastRumble = now
				Sfx.playAt("TileDrop", model:GetPivot().Position)
			end
		elseif typeof(fallsAt) == "number" then
			if warning == nil then
				warnings[model] = { looks = looksOf(model), fallsAt = fallsAt, outline = outline(model) }
				if not quiet and creaks[fallsAt] == nil then
					creaks[fallsAt] = Sfx.playAt("TileWarning", model:GetPivot().Position)
				end
			else
				warning.fallsAt = fallsAt
			end
		elseif warning ~= nil then
			-- The fight ended before it fell.
			warnings[model] = nil
			warning.outline:Destroy()
			stopCreak(warning.fallsAt)
			restore(warning.looks)
		end
	end

	local function watch(child: Instance)
		if not child:IsA("Model") then
			return
		end
		local model = child :: Model
		model:GetAttributeChangedSignal(TileSchedule.FALLS_AT_ATTRIBUTE):Connect(function()
			update(model, false)
		end)
		model:GetAttributeChangedSignal(TileSchedule.DROPPED_ATTRIBUTE):Connect(function()
			update(model, false)
		end)
		-- A player who arrives in the middle of a fight sees the warnings that are already on.
		update(model, true)
	end

	task.spawn(function()
		local tiles = Workspace:WaitForChild("Arena"):WaitForChild("Tiles")
		tiles.ChildAdded:Connect(watch)
		tiles.ChildRemoved:Connect(function(child: Instance)
			if child:IsA("Model") then
				warnings[child :: Model] = nil
			end
		end)
		for _, child in tiles:GetChildren() do
			watch(child)
		end
	end)

	local random = Random.new()
	RunService.RenderStepped:Connect(function()
		local now = Workspace:GetServerTimeNow()
		local warnSeconds = Config.tiles.warnSeconds
		for _, warning in warnings do
			local closeness = 1 - math.clamp((warning.fallsAt - now) / warnSeconds, 0, 1)
			local frequency = FLASH_START + (FLASH_END - FLASH_START) * closeness
			local flash = (math.sin(now * frequency * 2 * math.pi) + 1) / 2
			local reach = SHAKE_START + (SHAKE_END - SHAKE_START) * closeness
			local offset = Vector3.new(random:NextNumber(-reach, reach), 0, random:NextNumber(-reach, reach))
			local color = WARNING_DARK:Lerp(WARNING_LIGHT, flash)
			for _, look in warning.looks do
				look.part.Color = color
				look.part.CFrame = look.cframe + offset
			end
		end
	end)
end

return TileWarnings
