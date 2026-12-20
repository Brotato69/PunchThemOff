--!strict

-- Punch Park, the lobby mini-game. Builds the park on its marked spot in the lobby: targets sliding in lanes, a start
-- button and a score board. Punching the start button begins a round for that player (Config.park.roundSeconds);
-- every target they punch in it scores points (the golden one more) and flips down for a moment. The best score is
-- saved, and the board shows the best scores of the players in the server. A round pays a few coins (at most
-- Config.park.coinsPerRound, and Config.park.coinsPerDay a day). It never counts toward match stats.
--
-- The targets move by the server's clock (ParkRules.targetOffset): every screen moves its own copy the same way
-- (ParkView), and the server checks punches against where the clock says they are, so no positions are sent.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Log = require(ReplicatedStorage.Shared.Log)
local Net = require(ReplicatedStorage.Shared.Net)
local ParkRules = require(ReplicatedStorage.Shared.Game.ParkRules)
local Phase = require(ReplicatedStorage.Shared.Game.Phase)
local Safely = require(ReplicatedStorage.Shared.Safely)
local Trove = require(ReplicatedStorage.Packages.Trove)
local PlayerDataApi = require(script.Parent.Parent.Data.PlayerDataApi)
local MatchListener = require(script.Parent.Parent.Match.MatchListener)
local Punches = require(script.Parent.Parent.Match.Punches)

export type Options = {
	-- Records a finished round and pays the coins it earned (up to the daily limit). Nil when the player's data is not
	-- loaded.
	record: (player: Player, score: number, coins: number) -> PlayerDataApi.ParkRound?,
	-- A round paid coins; `balance` is the player's coins after it (for the analytics).
	onPaid: (player: Player, coins: number, balance: number) -> (),
	-- The player's saved best, for the board (nil when their data is not loaded).
	bestOf: (player: Player) -> number?,
}

export type PunchPark = {
	-- What can be punched right now (the targets that are up, and the start button), each with where it was over the
	-- last `window` seconds, for PunchService.
	bodies: (window: number) -> { Punches.Body },
	-- Whether this model is one of the park's targets or its start button.
	owns: (model: Model) -> boolean,
	-- A punch by the player (or test fighter) with this id hit `model`. Returns whether it counted.
	hit: (attackerId: number, model: Model) -> boolean,
	-- Ends the rounds of players who are put into a match (they cannot play on from the arena).
	listener: MatchListener.Listener,
	stop: () -> (),
}

type Round = {
	endsAt: number,
	score: number,
}

local RED = Color3.fromRGB(232, 64, 52)
local WHITE = Color3.fromRGB(255, 255, 255)
local GOLD = Color3.fromRGB(255, 196, 40)
local DARK = Color3.fromRGB(30, 36, 70)
local WOOD = Color3.fromRGB(150, 100, 60)
local LANE = Color3.fromRGB(255, 255, 255)
local FONT = Font.fromEnum(Enum.Font.FredokaOne)
-- How often the board is brought up to date, in seconds (also right after every round).
local BOARD_SECONDS = 5
-- How high the middle of a target (and the start button) is above the floor: the height where every body counts as
-- being punched (see PunchRules.standardMiddle).
local HIT_HEIGHT = Config.glove.standardMiddle

local PunchPark = {}

-- A part that is only for looks: nothing bumps into it, and the glove's hits do not look at parts.
local function piece(name: string, size: Vector3, cframe: CFrame, color: Color3, shape: Enum.PartType?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if shape ~= nil then
		part.Shape = shape
	end
	return part
end

-- A target: a round board on a post, its middle at hit height, facing the players' side of the park. Its pivot is on
-- the floor under the post, so tipping it over turns it around its foot.
local function buildTarget(index: number, target: Config.ParkTarget, floor: Vector3): Model
	local model = Instance.new("Model")
	model.Name = `Target{index}`
	local base = piece("Base", Vector3.new(1, 0.2, 1), CFrame.new(floor), WOOD)
	base.Transparency = 1
	base.Parent = model
	model.PrimaryPart = base
	-- Cylinders run along their X axis: turned upright for the post, and facing -X for the board.
	local upright = CFrame.Angles(0, 0, math.rad(90))
	piece(
		"Post",
		Vector3.new(HIT_HEIGHT, 0.4, 0.4),
		CFrame.new(floor + Vector3.new(0, HIT_HEIGHT / 2, 0)) * upright,
		WOOD,
		Enum.PartType.Cylinder
	).Parent =
		model
	local middle = floor + Vector3.new(0, HIT_HEIGHT, 0)
	local outer = if target.golden then GOLD else RED
	piece("Outer", Vector3.new(0.3, 3.6, 3.6), CFrame.new(middle), outer, Enum.PartType.Cylinder).Parent = model
	piece("Ring", Vector3.new(0.36, 2.4, 2.4), CFrame.new(middle), WHITE, Enum.PartType.Cylinder).Parent = model
	piece("Bullseye", Vector3.new(0.42, 1.1, 1.1), CFrame.new(middle), outer, Enum.PartType.Cylinder).Parent = model
	model:SetAttribute(ParkRules.TARGET_ATTRIBUTE, index)
	return model
end

-- The start button: a big red button on a wooden stand, with words floating over it.
local function buildStartButton(floor: Vector3): Model
	local model = Instance.new("Model")
	model.Name = "StartButton"
	local stand = piece(
		"Stand",
		Vector3.new(2, HIT_HEIGHT - 0.4, 2),
		CFrame.new(floor + Vector3.new(0, (HIT_HEIGHT - 0.4) / 2, 0)),
		WOOD
	)
	stand.Parent = model
	model.PrimaryPart = stand
	piece(
		"Button",
		Vector3.new(0.8, 2.6, 2.6),
		CFrame.new(floor + Vector3.new(0, HIT_HEIGHT, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		RED,
		Enum.PartType.Cylinder
	).Parent =
		model
	local billboard = Instance.new("BillboardGui")
	-- Sized in studs, so it gets smaller further away instead of covering the screen up close.
	billboard.Size = UDim2.fromScale(6, 2)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, HIT_HEIGHT + 2.2, 0)
	billboard.LightInfluence = 0
	billboard.MaxDistance = 80
	billboard.Adornee = stand
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "PUNCH TO START"
	label.TextScaled = true
	label.TextColor3 = WHITE
	label.FontFace = FONT
	local stroke = Instance.new("UIStroke")
	stroke.Color = DARK
	stroke.Thickness = 3
	stroke.Parent = label
	label.Parent = billboard
	billboard.Parent = stand
	return model
end

-- The score board, facing the park. Returns it and the text lines to fill in.
local function buildBoard(floor: Vector3, lineCount: number): (Model, { TextLabel })
	local model = Instance.new("Model")
	model.Name = "Board"
	local facing = CFrame.lookAt(floor, floor + Vector3.new(-1, 0, 0))
	local sign = piece("Sign", Vector3.new(9, 7, 0.4), facing * CFrame.new(0, 5.5, 0), DARK)
	sign.Parent = model
	model.PrimaryPart = sign
	piece("LeftPost", Vector3.new(0.5, 2, 0.5), facing * CFrame.new(-3.5, 1, 0), WOOD).Parent = model
	piece("RightPost", Vector3.new(0.5, 2, 0.5), facing * CFrame.new(3.5, 1, 0), WOOD).Parent = model

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Parent = gui
	local function line(order: number, text: string, height: number, color: Color3): TextLabel
		local label = Instance.new("TextLabel")
		label.LayoutOrder = order
		label.Size = UDim2.fromScale(0.9, height)
		label.BackgroundTransparency = 1
		label.Text = text
		label.TextScaled = true
		label.TextColor3 = color
		label.FontFace = FONT
		label.Parent = gui
		return label
	end
	line(1, "PUNCH PARK", 0.2, GOLD)
	line(2, `Hit the targets in {Config.park.roundSeconds} seconds!`, 0.1, WHITE)
	local lines: { TextLabel } = {}
	for index = 1, lineCount do
		table.insert(lines, line(2 + index, "", 0.7 / lineCount, WHITE))
	end
	gui.Parent = sign
	return model, lines
end

function PunchPark.start(options: Options): PunchPark
	local settings = Config.park
	local trove = Trove.new()

	local model = Instance.new("Model")
	model.Name = ParkRules.MODEL_NAME
	trove:Add(model)

	local targetModels: { Model } = {}
	for index, target in settings.targets do
		local lane = ParkRules.spot(Config.lobby, target.lane)
		local length = target.swing * 2 + 3
		piece("Lane", Vector3.new(0.6, 0.25, length), CFrame.new(lane + Vector3.new(0, 0.25, 0)), LANE).Parent = model
		local targetModel = buildTarget(index, target, lane)
		targetModel.Parent = model
		table.insert(targetModels, targetModel)
	end
	local startFloor = ParkRules.spot(Config.lobby, settings.startButton)
	local startButton = buildStartButton(startFloor)
	startButton.Parent = model
	local startMiddle = startFloor + Vector3.new(0, HIT_HEIGHT, 0)
	local board, boardLines = buildBoard(ParkRules.spot(Config.lobby, settings.board), settings.boardSize)
	board.Parent = model
	model.Parent = Workspace

	local rounds: { [Player]: Round } = {}

	local function refreshBoard()
		local entries: { { name: string, best: number } } = {}
		for _, player in Players:GetPlayers() do
			local best = options.bestOf(player)
			if best ~= nil and best > 0 then
				table.insert(entries, { name = player.DisplayName, best = best })
			end
		end
		table.sort(entries, function(a, b)
			return a.best > b.best
		end)
		for index, label in boardLines do
			local entry = entries[index]
			label.Text = if entry ~= nil
				then `{index}. {entry.name}   {entry.best}`
				elseif index == 1 then "Be the first on the board!"
				else ""
		end
	end

	local function endRound(player: Player, round: Round)
		if rounds[player] ~= round then
			return
		end
		rounds[player] = nil
		if player.Parent ~= Players then
			return
		end
		local recorded = options.record(player, round.score, ParkRules.coinsFor(round.score, settings))
		if recorded == nil then
			Net.parkResult:fire(player, round.score, round.score, false, 0, false)
		else
			Net.parkResult:fire(player, round.score, recorded.best, recorded.beaten, recorded.coins, recorded.capped)
			if recorded.coins > 0 then
				options.onPaid(player, recorded.coins, recorded.balance)
			end
		end
		local coins = if recorded ~= nil then recorded.coins else 0
		Log.info("Park", `{player.Name} scored {round.score} in Punch Park and earned {coins} coins`)
		refreshBoard()
	end

	local function startRound(player: Player, now: number)
		local round: Round = { endsAt = now + settings.roundSeconds, score = 0 }
		rounds[player] = round
		Net.parkRound:fire(player, round.endsAt, 0)
		task.delay(settings.roundSeconds, function()
			Safely.run("Park", function()
				endRound(player, round)
			end)
		end)
	end

	trove:Connect(Players.PlayerRemoving, function(player: Player)
		rounds[player] = nil
	end)
	trove:Add(task.spawn(function()
		while true do
			Safely.run("Park", refreshBoard)
			task.wait(BOARD_SECONDS)
		end
	end))

	local function targetIndex(target: Model): number?
		local index = target:GetAttribute(ParkRules.TARGET_ATTRIBUTE)
		return if typeof(index) == "number" and settings.targets[index] ~= nil then index else nil
	end

	local function downUntil(target: Model): number?
		local until_ = target:GetAttribute(ParkRules.DOWN_ATTRIBUTE)
		return if typeof(until_) == "number" then until_ else nil
	end

	return {
		bodies = function(window: number): { Punches.Body }
			local now = Workspace:GetServerTimeNow()
			local center = ParkRules.center(Config.lobby)
			local list: { Punches.Body } = {}
			for index, target in settings.targets do
				local targetModel = targetModels[index]
				if not ParkRules.isUp(downUntil(targetModel), now) then
					continue
				end
				local positions: { Vector3 } = {}
				for step = 0, 2 do
					local time = now - window * step / 2
					table.insert(positions, center + ParkRules.targetOffset(target, time) + Vector3.yAxis * HIT_HEIGHT)
				end
				table.insert(list, { model = targetModel, positions = positions })
			end
			table.insert(list, { model = startButton, positions = { startMiddle } })
			return list
		end,
		owns = function(candidate: Model): boolean
			return candidate == startButton or table.find(targetModels, candidate) ~= nil
		end,
		hit = function(attackerId: number, candidate: Model): boolean
			local now = Workspace:GetServerTimeNow()
			local player = Players:GetPlayerByUserId(attackerId)
			if candidate == startButton then
				if player == nil or rounds[player] ~= nil then
					return false
				end
				startRound(player, now)
				return true
			end
			local index = targetIndex(candidate)
			if index == nil or not ParkRules.isUp(downUntil(candidate), now) then
				return false
			end
			candidate:SetAttribute(ParkRules.DOWN_ATTRIBUTE, now + settings.targetDownSeconds)
			local round = if player ~= nil then rounds[player] else nil
			if player ~= nil and round ~= nil and now < round.endsAt then
				round.score += settings.targets[index].points
				Net.parkRound:fire(player, round.endsAt, round.score)
			end
			return true
		end,
		listener = {
			onStateChanged = function(state, previous)
				if state.phase ~= Phase.Intro or previous.phase == Phase.Intro then
					return
				end
				for _, userId in state.fighters do
					local player = Players:GetPlayerByUserId(userId)
					if player ~= nil and rounds[player] ~= nil then
						rounds[player] = nil
						-- A round that ends at 0 is no round: the screen stops showing it.
						Net.parkRound:fire(player, 0, 0)
					end
				end
			end,
		},
		stop = function()
			trove:Destroy()
		end,
	}
end

return PunchPark
