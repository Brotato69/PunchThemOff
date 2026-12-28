--!strict
local Contract = require(script.Parent.Contract)
local Station = require(script.Parent.Station)
local Types = require(script.Parent.Types)
local Rules = require(script.Parent.Rules)
local PopUpPunch = {}
local RED = Color3.fromRGB(238, 65, 56)
local GOLD = Color3.fromRGB(255, 195, 43)
local RISE = 0.15
local AIM = Color3.fromRGB(71, 245, 197)
local STANDBY = Color3.fromRGB(119, 88, 157)
function PopUpPunch.create(model: Model, _api: Types.Api): Types.Station
	local b = Station.base(model, "PopUpPunch", "POP-UP PUNCH", 20)
	local folder = Contract.folder(model, "Targets")
	local targets: { Types.Target } = {}
	local poses: { CFrame } = {}
	local bodies: { BasePart } = {}
	for i = 1, 5 do
		local t = Station.target(folder, string.format("Target%02d", i))
		assert(t.model.PrimaryPart == t.point, "Target.PrimaryPart must be Hitbox")
		table.insert(targets, t)
		table.insert(poses, t.model:GetPivot())
		table.insert(bodies, Contract.part(t.model, "Body"))
	end
	local rings: { BasePart } = {}
	for i = 1, 5 do
		table.insert(rings, Contract.part(model, string.format("Hole%02d", i)))
	end
	local random = Random.new()
	local function down(i: number)
		local t = targets[i]
		rings[i].Color = STANDBY
		rings[i].Material = Enum.Material.SmoothPlastic
		t.enabled = false
		t.model:PivotTo(poses[i] - Vector3.yAxis * 6)
		bodies[i].Color = RED
	end
	local function reset()
		for i = 1, #targets do
			down(i)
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
		targets = targets,
		start = function(r)
			reset()
			r.data.index = 0
			r.data.last = 0
			r.data.combo = 0
			r.data.nextAt = r.started + 1.75
			r.data.status = "Stand on the yellow ring"
		end,
		hit = function(r, m, _dir, now)
			local i: number = r.data.index
			if i == 0 or targets[i].model ~= m or not targets[i].enabled or now >= r.data.expires then
				return false
			end
			local combo = r.data.combo + 1
			r.data.combo = combo
			local points = Rules.comboPoints(combo, r.data.gold)
			r.score += points
			down(i)
			rings[i].Color = AIM
			rings[i].Material = Enum.Material.Neon
			r.data.status = string.format("+%d  •  %d in a row!", points, combo)
			r.data.index = 0
			r.data.nextAt = now + 0.39
			return true
		end,
		tick = function(r, now, _dt)
			local i: number = r.data.index
			if i ~= 0 then
				if now >= r.data.expires then
					down(i)
					r.data.combo = 0
					r.data.index = 0
					r.data.status = "Missed!  •  Start a new streak"
					r.data.nextAt = now + 0.4
				else
					local progress = math.clamp((now - r.data.upAt) / RISE, 0, 1)
					if not targets[i].enabled then
						targets[i].model:PivotTo(poses[i] - Vector3.yAxis * (6 * (1 - progress) ^ 2))
					end
					rings[i].Color = if r.data.expires - now < 0.38 then RED elseif r.data.gold then GOLD else AIM
					targets[i].enabled = progress >= 1
				end
				return
			end
			if now < r.data.nextAt then
				return
			end
			local previous = r.data.last
			if previous > 0 then
				down(previous)
			end
			i = random:NextInteger(1, if previous > 0 then #targets - 1 else #targets)
			if previous > 0 and i >= previous then
				i += 1
			end
			r.data.index = i
			r.data.last = i
			r.data.upAt = now
			local elapsed = now - r.started
			r.data.gold = Rules.goldTarget(r.data.combo, elapsed)
			local bonus = Rules.comboPoints(r.data.combo + 1, r.data.gold)
			r.data.status = string.format(
				"%s  •  +%d  •  Streak %d",
				if r.data.gold then "GOLD!" elseif elapsed >= 15 then "RUSH!" else "HIT",
				bonus,
				r.data.combo
			)
			rings[i].Material = Enum.Material.Neon
			rings[i].Color = if r.data.gold then GOLD else AIM
			bodies[i].Color = if r.data.gold then GOLD else RED
			r.data.expires = now + Rules.popWindow(now - r.started)
			targets[i].readyAt = now + RISE
		end,
		finish = function(_r, _completed)
			reset()
		end,
	}
end
return PopUpPunch
