--!strict
-- Decorative arcade dummy: a genuine server-validated outward glove hit, not a match fighter.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Rules = require(ReplicatedStorage.Shared.Game.FirstPunchRules)
local Punches = require(script.Parent.Parent.Match.Punches)
local FirstPunch = {}
export type Service = {
	owns: (Model) -> boolean,
	canHit: (number, Model) -> boolean,
	bodies: () -> { Punches.Body },
	hit: (number, Model) -> boolean,
	stop: () -> (),
}
export type Options = {
	lobby: Model,
	waterTop: number,
	canPractice: (Player) -> boolean,
	onFirstHit: (Player) -> (),
}
local function part(parent: Instance, name: string): BasePart
	local p = parent:FindFirstChild(name)
	assert(p and p:IsA("BasePart") and p.Anchored, name .. " must be an anchored BasePart")
	return p
end
function FirstPunch.start(options: Options): Service?
	if options.lobby.Name ~= "GloveBay" then
		return nil
	end -- not yet built: retain original tutorial.
	local pier = options.lobby:FindFirstChild("ArrivalPier")
	assert(pier and pier:IsA("Model"), "Missing ArrivalPier")
	local model = pier:FindFirstChild("FirstPunchDummy")
	assert(model and model:IsA("Model"), "Missing FirstPunchDummy")
	local hitbox = part(model, "Hitbox")
	assert(model.PrimaryPart == hitbox, "FirstPunchDummy.PrimaryPart must be Hitbox")
	assert(
		hitbox.Transparency == 1 and not hitbox.CanCollide and not hitbox.CanQuery,
		"Hitbox must be invisible/noncollidable/nonqueryable"
	)
	local splash = part(pier, "SplashPoint")
	local home = model:GetPivot()
	local point = Vector3.new(splash.Position.X, options.waterTop, splash.Position.Z)
	assert(
		(Vector3.new(point.X, home.Position.Y, point.Z) - home.Position).Magnitude >= 3,
		"SplashPoint must be out over water"
	)
	local ready = true
	local readyAt = -math.huge
	local started = 0
	local splashed = false
	local stopped = false
	local pending: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any
	model:SetAttribute("Ready", true)
	model:SetAttribute("SplashAt", point)
	model:SetAttribute("SplashSerial", 0)
	local splashSerial = 0
	local function reset()
		model:PivotTo(home)
		ready = true
		readyAt = os.clock()
		model:SetAttribute("Ready", true)
	end
	local step = RunService.Heartbeat:Connect(function()
		if stopped or ready then
			return
		end
		local elapsed = os.clock() - started
		if elapsed >= Rules.FLIGHT_SECONDS + Rules.RESET_SECONDS then
			reset()
			return
		end
		local pos, t = Rules.flight(home.Position, point - Vector3.yAxis * 1.6, elapsed)
		model:PivotTo(CFrame.new(pos) * home.Rotation * CFrame.Angles(t * math.pi, 0, -t * 0.7))
		if elapsed >= Rules.FLIGHT_SECONDS and not splashed then
			splashed = true
			splashSerial += 1
			model:SetAttribute("SplashSerial", splashSerial)
		end
	end)
	local function canHit(id: number, candidate: Model): boolean
		local player = Players:GetPlayerByUserId(id)
		return not stopped
			and ready
			and model.Parent ~= nil
			and candidate == model
			and player ~= nil
			and options.canPractice(player)
	end
	return {
		owns = function(candidate)
			return candidate == model
		end,
		canHit = canHit,
		bodies = function()
			if not ready or stopped or model.Parent == nil then
				return {}
			end
			local body: Punches.Body = {
				kind = "Target",
				model = model,
				during = function(from, _to)
					-- Do not credit a delayed hit from the dummy's previous appearance.
					return if ready and from >= readyAt then { hitbox.Position } else {}
				end,
			}
			return { body }
		end,
		hit = function(id, candidate)
			if not canHit(id, candidate) then
				return false
			end
			local player = Players:GetPlayerByUserId(id)
			if not player then
				return false
			end
			ready = false
			splashed = false
			started = os.clock()
			model:SetAttribute("Ready", false)
			-- Completion may wait for profile loading; do not block punch dispatch or animation.
			if not pending[player] then
				pending[player] = true
				task.spawn(function()
					local ok, problem = pcall(function(): boolean
						options.onFirstHit(player)
						return true
					end)
					pending[player] = nil
					if not ok then
						warn("[First Punch] " .. tostring(problem))
					end
				end)
			end
			return true
		end,
		stop = function()
			stopped = true
			step:Disconnect()
			reset()
		end,
	}
end
return FirstPunch
