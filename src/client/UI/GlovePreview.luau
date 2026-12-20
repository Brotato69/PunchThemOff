--!strict

-- The Locker's live preview: a glove on its spring punching again and again over the sea, in the glove skin and spring
-- style given, and at the end of each punch the hit effect's star with the comic text set's word on it (its light word,
-- then the medium one, then the heavy one). It shows what it is given: what the player wears, or what they are trying
-- on. Drawn in a ViewportFrame, so nothing is added to the world, and it only moves while the Locker is open.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(ReplicatedStorage.Shared.Game.Cosmetics)
local PunchRules = require(ReplicatedStorage.Shared.Game.PunchRules)
local Vide = require(ReplicatedStorage.Packages.Vide)
local GloveRig = require(script.Parent.Parent.Punch.GloveRig)
local BurstArt = require(script.Parent.BurstArt)
local Style = require(script.Parent.Style)

local create = Vide.create

-- A punch starts every this many seconds. The glove moves with a match's timing (Config.glove), but reaches only this
-- far, in studs, so the glove can be shown big and the whole punch still fits.
local PUNCH_EVERY = 1.4
local REACH = 4.5
-- The scene: the body's middle is at the origin, facing along +X, so the glove punches to the right. The camera looks
-- at it from the front and a little above, seeing this many degrees from top to bottom.
local ROOT = CFrame.lookAt(Vector3.zero, Vector3.xAxis)
local CAMERA = CFrame.lookAt(Vector3.new(4.9, 2.4, 10.5), Vector3.new(4.1, 0.3, 0))
local FIELD_OF_VIEW = 36
-- The shoulder the spring comes out of.
local SHOULDER_COLOR = Color3.fromRGB(70, 78, 120)
-- The burst: how far past the glove's middle it pops (studs), how big it is (a share of the preview's height), how
-- long it stays, how far it is tilted either way (degrees), and how much bigger than that it gets for a moment as it
-- pops in with a bounce.
local BURST_AHEAD = 0.8
local BURST_SIZE = 0.55
local BURST_SECONDS = 0.35
local BURST_TILT = 15
local BURST_BOUNCE = 1.15
-- The room kept between the word and the preview's right edge, as a share of the preview's width.
local EDGE_ROOM = 0.03
-- The damage the comic word is picked for on each punch in turn: the light, the medium and the heavy word.
local WORD_DAMAGE = { 33, 66, 99 }
-- The sky and the sea behind it.
local BACKDROP = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(110, 190, 255)),
	ColorSequenceKeypoint.new(0.6, Color3.fromRGB(185, 232, 255)),
	ColorSequenceKeypoint.new(0.61, Color3.fromRGB(50, 160, 225)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(25, 105, 185)),
})

export type Props = {
	-- The ids of the glove skin, spring style, hit effect and comic text set to show ("" for no comic text).
	glove: () -> string,
	spring: () -> string,
	hit: () -> string,
	comic: () -> string,
	-- Whether it moves (the Locker is open).
	running: () -> boolean,
	-- Its size in pixels.
	size: Vector2,
}

-- Where a point of the scene shows on the preview, as shares of its width and height.
local function onScreen(point: Vector3, aspect: number): UDim2
	local seen = CAMERA:PointToObjectSpace(point)
	local depth = -seen.Z
	local half = math.tan(math.rad(FIELD_OF_VIEW) / 2)
	local x = seen.X / depth / (half * aspect)
	local y = seen.Y / depth / half
	return UDim2.fromScale((x + 1) / 2, (1 - y) / 2)
end

local function GlovePreview(props: Props): Instance
	local glove = Config.glove
	local camera = create("Camera")({ CFrame = CAMERA, FieldOfView = FIELD_OF_VIEW }) :: Camera
	local viewport = create("ViewportFrame")({
		Name = "Viewport",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		CurrentCamera = camera,
		Ambient = Color3.fromRGB(170, 170, 185),
		LightColor = Color3.new(1, 1, 1),
		LightDirection = Vector3.new(-1, -2, -1.5),
		camera,
		create("Part")({
			Name = "Shoulder",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * 1.4,
			CFrame = CFrame.new(0, glove.heldHeight, 0),
			Color = SHOULDER_COLOR,
			Material = Enum.Material.SmoothPlastic,
			Anchored = true,
		}),
	}) :: ViewportFrame

	-- The glove, built again whenever the glove skin or spring style changes.
	local rig: GloveRig.GloveRig? = nil
	Vide.effect(function()
		local built = GloveRig.new(viewport, Catalogue.gloveLook(props.glove()), Catalogue.springLook(props.spring()))
		built.pose(ROOT, 0)
		rig = built
		Vide.cleanup(function()
			built.destroy()
			if rig == built then
				rig = nil
			end
		end)
	end)

	-- The burst pops where the glove is at full reach, but no further right than lets its word (wider than the star)
	-- stay inside the preview, even at the top of its bounce.
	local aspect = props.size.X / props.size.Y
	local reachedAt = PunchRules.heldPosition(Vector3.zero, Vector3.xAxis, glove)
		+ Vector3.xAxis * (REACH + BURST_AHEAD)
	local at = onScreen(reachedAt, aspect)
	local halfWord = BurstArt.WORD_WIDTH * BURST_SIZE / aspect / 2 * BURST_BOUNCE
	local pop = create("UIScale")({ Scale = 0 }) :: UIScale
	local burst = create("Frame")({
		Name = "Burst",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(math.min(at.X.Scale, 1 - halfWord - EDGE_ROOM), at.Y.Scale),
		Size = UDim2.fromScale(BURST_SIZE, BURST_SIZE),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		BackgroundTransparency = 1,
		pop,
	}) :: Frame
	local random = Random.new()
	local shown: Frame? = nil
	local function showBurst(punch: number)
		if shown ~= nil then
			shown:Destroy()
		end
		local star = BurstArt.star(Catalogue.hitLook(props.hit()))
		star.Rotation = random:NextNumber(-BURST_TILT, BURST_TILT)
		local comic = Catalogue.comicLook(props.comic())
		if comic ~= nil then
			local word = BurstArt.word(Cosmetics.comicWord(comic, WORD_DAMAGE[punch % #WORD_DAMAGE + 1]), comic, 2)
			word.Rotation = -star.Rotation + random:NextNumber(-8, 8)
			word.Parent = star
		end
		star.Parent = burst
		shown = star
		local effects = Config.effects
		pop.Scale = 0.2
		TweenService:Create(
			pop,
			TweenInfo.new(effects.burstInSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1 }
		):Play()
		task.delay(effects.burstInSeconds + BURST_SECONDS, function()
			if shown == star then
				TweenService:Create(
					pop,
					TweenInfo.new(effects.burstOutSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.In),
					{ Scale = 0 }
				):Play()
			end
		end)
	end

	-- Punching, while the Locker is open.
	Vide.effect(function()
		if not props.running() then
			return
		end
		local started = os.clock()
		local punch = -1
		local popped = false
		local connection = RunService.RenderStepped:Connect(function()
			local elapsed = os.clock() - started
			local count = elapsed // PUNCH_EVERY
			local into = elapsed - count * PUNCH_EVERY
			if count ~= punch then
				punch = count
				popped = false
			end
			if rig ~= nil then
				rig.pose(ROOT, PunchRules.extension(into, glove) * REACH / glove.reach)
			end
			if not popped and into >= glove.extendTime then
				popped = true
				showBurst(punch)
			end
		end)
		Vide.cleanup(function()
			connection:Disconnect()
			pop.Scale = 0
		end)
	end)

	return create("Frame")({
		Name = "Preview",
		Size = UDim2.fromOffset(props.size.X, props.size.Y),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Style.corner(14),
		Style.edge(3),
		create("UIGradient")({ Rotation = 90, Color = BACKDROP }),
		viewport,
		burst,
	})
end

return GlovePreview
