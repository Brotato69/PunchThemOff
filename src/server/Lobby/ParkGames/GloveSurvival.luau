--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local PunchRules = require(ReplicatedStorage.Shared.Game.PunchRules)
local Bodies = require(ReplicatedStorage.Shared.Game.Bodies)
local Contract = require(script.Parent.Contract)
local Station = require(script.Parent.Station)
local Types = require(script.Parent.Types)
local Rules = require(script.Parent.Rules)
local GloveSurvival = {}
-- Reserved, never a Roblox user or the small negative Studio test-fighter ids.
local LAUNCHER_ID = -900001
type Launcher = {
	model: Model,
	origin: BasePart,
	fist: BasePart,
	spring: BasePart,
	warning: BasePart,
	thumb: BasePart,
	cuff: BasePart,
	lamp: BasePart,
}
function GloveSurvival.create(model: Model, api: Types.Api): Types.Station
	local b = Station.base(model, "GloveSurvival", "GLOVE SURVIVAL", 30)
	local folder = Contract.folder(model, "Launchers")
	local launchers: { Launcher } = {}
	local rng = Random.new()
	for i = 1, 6 do
		local m = Contract.model(folder, string.format("Launcher%02d", i))
		table.insert(launchers, {
			model = m,
			thumb = Contract.part(m, "Thumb"),
			cuff = Contract.part(m, "Cuff"),
			lamp = Contract.part(m, "Lamp"),
			origin = Contract.part(m, "Origin"),
			fist = Contract.part(m, "Fist"),
			spring = Contract.part(m, "Spring"),
			warning = Contract.part(m, "Warning"),
		})
	end
	local function draw(l: Launcher, direction: Vector3, extension: number, warning: boolean)
		local start = l.origin.Position
		local inset = 0.45
		local center = start + direction * extension
		l.fist.CFrame = CFrame.lookAt(center, center + direction)
		l.cuff.CFrame = l.fist.CFrame * CFrame.new(0, 0, 0.94) * CFrame.Angles(0, math.pi / 2, 0)
		l.thumb.CFrame = l.fist.CFrame * CFrame.new(0.91, 0.27, 0.15)
		l.lamp.Color = if warning then Color3.fromRGB(255, 178, 38) else Color3.fromRGB(47, 234, 235)
		local length = math.max(0.15, extension + inset)
		l.spring.Size = Vector3.new(l.spring.Size.X, l.spring.Size.Y, length)
		local middle = start + direction * (extension - inset) / 2
		l.spring.CFrame = CFrame.lookAt(middle, middle + direction)
		local line = start + direction * (Config.glove.reach / 2)
		l.warning.Size = Vector3.new(2.8, 0.10, Config.glove.reach)
		line = Vector3.new(line.X, l.warning.Position.Y, line.Z)
		l.warning.CFrame = CFrame.lookAt(line, line + direction)
		l.warning.Transparency = if warning then 0.3 else 1
	end
	local function home(l: Launcher)
		local d = Contract.flat(l.origin.CFrame.LookVector)
		draw(l, if d.Magnitude > 0.01 then d.Unit else Vector3.zAxis, 0, false)
	end
	local function reset()
		api.cancelLauncher(LAUNCHER_ID)
		for _, l in launchers do
			home(l)
		end
	end
	local function stopAttack(r: Types.Round, now: number)
		if r.data.fireAt and not r.data.retractAt then
			r.data.retractFrom = PunchRules.extension(now - r.data.fireAt, Config.glove)
			r.data.retractAt = now
		end
	end
	reset()
	return {
		id = b.id,
		title = b.title,
		seconds = b.seconds,
		startButton = b.startButton,
		zone = b.zone,
		scoreLabel = b.scoreLabel,
		boardLabel = b.boardLabel,
		targets = {},
		launcherId = LAUNCHER_ID,
		start = function(r)
			reset()
			r.data.index = 0
			r.data.nextAt = r.started + 1.65
			r.data.lives = 3
			r.data.status = "Dodge or punch back!"
			r.data.warningAt = nil
			r.data.fireAt = nil
			r.data.retractAt = nil
			r.data.last = 0
		end,
		hit = function(_r, _model, _direction, _now)
			return false
		end,
		tick = function(r, now, _dt)
			local elapsed = now - r.started
			local wave = Rules.wave(elapsed)
			local lives: number = r.data.lives
			if lives == 0 then
				r.finish = true
				return
			end
			if elapsed > 1.3 then
				r.data.status = string.format("Wave %d/3   %s", wave, string.rep("♥", lives))
			end
			r.score = Rules.survivalScore(elapsed, false)
			if now >= r.deadline then
				r.score = Rules.survivalScore(elapsed, true)
				r.finish = true
				return
			end
			local i: number = r.data.index
			if i == 0 then
				if now < r.data.nextAt then
					return
				end
				local _, root = Bodies.living(r.character)
				if not root then
					return
				end
				-- Only fire from launchers that can reach the player, with a different angle when possible.
				local choices: { number } = {}
				local fallback = 1
				local nearest = math.huge
				for index, cannon in launchers do
					local dist = Contract.flat(root.Position - cannon.origin.Position).Magnitude
					if dist < nearest then
						nearest = dist
						fallback = index
					end
					if dist <= Config.glove.reach + 0.55 and dist > 1.5 and index ~= r.data.last then
						table.insert(choices, index)
					end
				end
				i = if #choices > 0 then choices[rng:NextInteger(1, #choices)] else fallback
				r.data.index = i
				r.data.last = i
				local l = launchers[i]
				l.warning.Color = Color3.fromRGB(255, 184, 47)
				local flat = Contract.flat(root.Position - l.origin.Position)
				r.data.direction = if flat.Magnitude > 0.01
					then flat.Unit
					else Contract.flat(l.origin.CFrame.LookVector).Unit
				r.data.warningAt = now
				r.data.warning = Rules.warningTime(wave)
				draw(l, r.data.direction, 0, true)
				return
			end
			local l = launchers[i]
			local direction: Vector3 = r.data.direction
			local fireAt: number? = r.data.fireAt
			if not fireAt then
				local warning: number = r.data.warning
				if now - r.data.warningAt >= warning * 0.6 then
					l.warning.Color = Color3.fromRGB(255, 55, 78)
					l.lamp.Color = l.warning.Color
				end
				if now - r.data.warningAt >= warning then
					local started = api.punchFrom(LAUNCHER_ID, l.model, l.origin.Position, direction)
					if started then
						r.data.fireAt = started
					end
				end
				return
			end
			local extension: number
			local retractAt: number? = r.data.retractAt
			local done: boolean
			if retractAt then
				extension = PunchRules.springBack(r.data.retractFrom, now - retractAt, Config.glove)
				done = now - retractAt >= Config.glove.retractTime
			else
				extension = PunchRules.extension(now - fireAt, Config.glove)
				-- Keep the launcher associated with the round until lag settlement has finished.
				done = now - fireAt >= math.max(PunchRules.duration(Config.glove), Config.glove.settleSeconds)
			end
			draw(l, direction, extension, false)
			if done then
				home(l)
				api.cancelLauncher(LAUNCHER_ID)
				r.data.index = 0
				r.data.fireAt = nil
				r.data.retractAt = nil
				r.data.nextAt = now + 0.44 - 0.13 * (wave - 1)
			end
		end,
		launcherHit = function(r, victim, point, direction)
			if r.data.index == 0 or not r.data.fireAt or r.data.retractAt then
				return false
			end
			-- Actual collision is the same adaptive body sweep used in normal matches.
			-- Park hit has a controlled hop, no match damage/elimination/credit.
			stopAttack(r, os.clock())
			api.cancelLauncher(LAUNCHER_ID)
			r.data.lives = Rules.hearts(r.data.lives, false)
			api.bump(victim, point - direction * 2)
			return true
		end,
		clash = function(r, _clash)
			stopAttack(r, os.clock())
			r.data.lives = Rules.hearts(r.data.lives, true)
		end,
		finish = function(_r, _completed)
			reset()
		end,
	}
end
return GloveSurvival
