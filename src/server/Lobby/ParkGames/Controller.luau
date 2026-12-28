--!strict
-- One server-owned attempt per station, one station per player. No reward from a client.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Bodies = require(ReplicatedStorage.Shared.Game.Bodies)
local Phase = require(ReplicatedStorage.Shared.Game.Phase)
local Punches = require(script.Parent.Parent.Parent.Match.Punches)
local PlayerDataApi = require(script.Parent.Parent.Parent.Data.PlayerDataApi)
local MatchListener = require(script.Parent.Parent.Parent.Match.MatchListener)
local Contract = require(script.Parent.Contract)
local Types = require(script.Parent.Types)
local Rules = require(script.Parent.Rules)
type Station = Types.Station
type Round = Types.Round
type Target = Types.Target
type Options = {
	api: Types.Api,
	canStart: (Player) -> boolean,
	record: (Player, string, number, number) -> PlayerDataApi.ParkRound?,
	bestOf: (Player, string) -> number?,
	onPaid: (Player, number, number) -> (),
}
local factories = {
	PopUpPunch = require(script.Parent.PopUpPunch).create,
	GloveSurvival = require(script.Parent.GloveSurvival).create,
}
local Controller = {}
function Controller.start(options: Options)
	local instances: { Station } = {}
	local byModel: { [Model]: Station } = {}
	local targetOf: { [Model]: Target } = {}
	local byLauncher: { [number]: Station } = {}
	local rounds: { [Station]: Round } = {}
	local standby: { [Station]: CFrame } = {}
	local occupied: { [Player]: Station } = {}
	local root = Workspace:FindFirstChild("PunchPark")
	for _, id in { "PopUpPunch", "GloveSurvival" } do
		local create = factories[id]
		local model = if root then root:FindFirstChild(id) else nil
		if not create then
			continue
		end
		if not model or not model:IsA("Model") then
			warn("[Punch Park] Missing named Studio model or module: " .. id)
			continue
		end
		local ok, result = pcall(function()
			return create(model, options.api)
		end)
		if not ok then
			warn("[Punch Park] Disabled " .. id .. ": " .. tostring(result))
			continue
		end
		local station: Station = result
		standby[station] = station.startButton.model:GetPivot()
		table.insert(instances, station)
		if station.launcherId then
			byLauncher[station.launcherId] = station
		end
		for _, t in { station.startButton, table.unpack(station.targets) } do
			byModel[t.model] = station
			targetOf[t.model] = t
		end
		station.scoreLabel.Text = "PUNCH TO START"
	end
	local function board(station: Station)
		local entries: { { name: string, score: number } } = {}
		for _, player in Players:GetPlayers() do
			local best = options.bestOf(player, station.id)
			if best and best > 0 then
				table.insert(entries, { name = player.DisplayName, score = best })
			end
		end
		table.sort(entries, function(a, b)
			return a.score > b.score
		end)
		local lines = { "TOP SCORES" }
		for i = 1, math.min(5, #entries) do
			table.insert(lines, string.format("%d. %s  %d", i, entries[i].name, entries[i].score))
		end
		if #entries == 0 then
			table.insert(lines, "Be the first!")
		end
		station.boardLabel.Text = table.concat(lines, "\n")
	end
	local function allowed(r: Round, station: Station): boolean
		local humanoid, rootPart = Bodies.living(r.character)
		return r.player.Parent == Players
			and r.player.Character == r.character
			and options.canStart(r.player)
			and humanoid ~= nil
			and rootPart ~= nil
			and Contract.inside(station.zone, rootPart.Position)
	end
	local function finish(station: Station, completed: boolean)
		local r = rounds[station]
		if not r then
			return
		end
		rounds[station] = nil
		occupied[r.player] = nil
		station.finish(r, completed)
		station.startButton.model:PivotTo(standby[station])
		station.startButton.readyAt = os.clock()
		station.startButton.enabled = true
		station.scoreLabel.Text = "PUNCH TO START"
		if r.player.Parent ~= Players then
			return
		end
		r.player:SetAttribute("ParkGame", nil)
		r.player:SetAttribute("ParkStatus", nil)
		Net.parkRound:fire(r.player, 0, 0)
		if not completed then
			return
		end
		-- All activities share one daily cap. Reward thresholds differ so high scores don't inflate the economy.
		local coins = Rules.coins(station.id, r.score, Config.park.coinsPerRound)
		local record = options.record(r.player, station.id, r.score, coins)
		if record then
			Net.parkResult:fire(r.player, r.score, record.best, record.beaten, record.coins, record.capped)
			if record.coins > 0 then
				options.onPaid(r.player, record.coins, record.balance)
			end
		else
			Net.parkResult:fire(r.player, r.score, r.score, false, 0, false)
		end
		board(station)
	end
	local function begin(station: Station, player: Player, now: number): boolean
		local character = player.Character
		local _, rootPart = Bodies.living(character)
		if
			not character
			or not rootPart
			or not options.canStart(player)
			or occupied[player]
			or rounds[station]
			or not Contract.inside(station.zone, rootPart.Position)
		then
			return false
		end
		local r: Round = {
			player = player,
			character = character,
			started = now,
			deadline = now + station.seconds,
			score = 0,
			finish = false,
			data = {},
		}
		rounds[station] = r
		occupied[player] = station
		player:SetAttribute("ParkGame", station.title)
		station.startButton.enabled = false
		station.startButton.model:PivotTo(standby[station] - Vector3.yAxis * 8)
		station.start(r)
		Net.parkRound:fire(player, Workspace:GetServerTimeNow() + station.seconds, 0)
		return true
	end
	local function canHit(id: number, model: Model): boolean
		local station = byModel[model]
		local target = targetOf[model]
		local player = Players:GetPlayerByUserId(id)
		if
			not station
			or not target
			or not player
			or not target.enabled
			or not model:IsDescendantOf(Workspace)
			or os.clock() < target.readyAt
		then
			return false
		end
		local r = rounds[station]
		if target == station.startButton then
			local _, rootPart = Bodies.living(player.Character)
			return r == nil
				and occupied[player] == nil
				and options.canStart(player)
				and rootPart ~= nil
				and Contract.inside(station.zone, rootPart.Position)
		end
		return r ~= nil and r.player == player and os.clock() < r.deadline and allowed(r, station)
	end
	local lastBoard = 0
	local lastHud: { [Station]: number } = {}
	local connection = RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		for _, s in instances do
			local r = rounds[s]
			if r then
				if not allowed(r, s) then
					-- Walking/falling off survival raft ends the attempt; other modes cancel on exit.
					local humanoid = Bodies.living(r.character)
					local same = humanoid ~= nil and r.player.Character == r.character and options.canStart(r.player)
					finish(s, s.id == "GloveSurvival" and same and r.player.Parent == Players)
					continue
				end
				if now < r.deadline or s.id == "GloveSurvival" then
					s.tick(r, now, dt)
				end
				if r.finish or now >= r.deadline then
					finish(s, true)
				else
					local status = r.data.status or ""
					if r.player:GetAttribute("ParkStatus") ~= status then
						r.player:SetAttribute("ParkStatus", status)
					end
					s.scoreLabel.Text = string.format(
						"%s\n%d POINTS • %ds",
						status,
						r.score,
						math.max(0, math.ceil(r.deadline - now))
					)
					if not lastHud[s] or now - lastHud[s] >= 0.2 then
						Net.parkRound:fire(
							r.player,
							Workspace:GetServerTimeNow() + math.max(0, r.deadline - now),
							r.score
						)
						lastHud[s] = now
					end
				end
			end
			if now - lastBoard >= 5 then
				board(s)
			end
		end
		if now - lastBoard >= 5 then
			lastBoard = now
		end
	end)
	local leaving = Players.PlayerRemoving:Connect(function(player)
		local s = occupied[player]
		if s then
			finish(s, false)
		end
	end)
	local listener: MatchListener.Listener = {
		onStateChanged = function(state, previous)
			if state.phase ~= Phase.Intro or previous.phase == Phase.Intro then
				return
			end
			for _, id in state.fighters do
				local p = Players:GetPlayerByUserId(id)
				local s = if p then occupied[p] else nil
				if s then
					finish(s, false)
				end
			end
		end,
	}
	return {
		bodies = function(): { Punches.Body }
			local list: { Punches.Body } = {}
			for model, t in targetOf do
				if t.enabled and model:IsDescendantOf(Workspace) then
					table.insert(list, {
						kind = "Target",
						model = model,
						during = function(from, _to)
							-- Target never existed for punches rewound before activation.
							if not t.enabled or from < t.readyAt then
								return {}
							end
							return { t.point.Position }
						end,
					})
				end
			end
			return list
		end,
		owns = function(model: Model): boolean
			return byModel[model] ~= nil
		end,
		canHit = canHit,
		hit = function(id: number, model: Model, direction: Vector3): boolean
			if not canHit(id, model) then
				return false
			end
			local s = byModel[model]
			local p = Players:GetPlayerByUserId(id)
			if not p then
				return false
			end
			if s.startButton.model == model then
				return begin(s, p, os.clock())
			end
			local r = rounds[s]
			return r ~= nil and s.hit(r, model, direction, os.clock())
		end,
		isLauncher = function(id: number): boolean
			return byLauncher[id] ~= nil
		end,
		launcherMayHit = function(id: number, victim: Model): boolean
			local s = byLauncher[id]
			local r = if s then rounds[s] else nil
			return s ~= nil and r ~= nil and victim == r.character and allowed(r, s)
		end,
		launcherHit = function(id: number, victim: Model, point: Vector3, direction: Vector3): boolean
			local s = byLauncher[id]
			local r = if s then rounds[s] else nil
			return s ~= nil
				and r ~= nil
				and r.character == victim
				and allowed(r, s)
				and s.launcherHit ~= nil
				and s.launcherHit(r, victim, point, direction)
		end,
		mayClash = function(a: number, b: number): boolean
			local s = byLauncher[a] or byLauncher[b]
			if not s then
				return false
			end
			local r = rounds[s]
			local other = if byLauncher[a] then b else a
			return r ~= nil and r.player.UserId == other and allowed(r, s)
		end,
		clash = function(clash: Punches.Clash): boolean
			for _, id in clash.attackers do
				local s = byLauncher[id]
				if s then
					local r = rounds[s]
					if r and s.clash then
						s.clash(r, clash)
					end
					return true -- Do NOT route through match hit credit or analytics.
				end
			end
			return false
		end,
		listener = listener,
		stop = function()
			connection:Disconnect()
			leaving:Disconnect()
			for _, s in instances do
				finish(s, false)
			end
		end,
	}
end
return Controller
