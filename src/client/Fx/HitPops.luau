--!strict

-- Lets a body that was hit fly off on this screen the moment the server says so, and not only when Roblox's picture of
-- it gets there (see HitPop, which says where it goes). It moves the parts that are drawn here, for a tenth of a second;
-- after that Roblox draws the flight as the server has it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Bodies = require(ReplicatedStorage.Shared.Game.Bodies)
local Config = require(ReplicatedStorage.Shared.Config)
local HitPop = require(ReplicatedStorage.Shared.Game.HitPop)
local KnockRules = require(ReplicatedStorage.Shared.Game.KnockRules)
local Net = require(ReplicatedStorage.Shared.Net)

local HitPops = {}

type Pop = {
	startedAt: number,
	move: Vector3,
	-- Which share of the move it has made.
	done: number,
}

-- Moves everything of a body by this much. (A body that goes limp falls apart into pieces: each of them.)
local function shift(body: Model, by: Vector3)
	local seen: { [BasePart]: boolean } = {}
	local pieces: { BasePart } = {}
	local places: { CFrame } = {}
	for _, part in body:GetDescendants() do
		local piece = if part:IsA("BasePart") then part.AssemblyRootPart else nil
		if piece ~= nil and not seen[piece] then
			seen[piece] = true
			table.insert(pieces, piece)
			table.insert(places, piece.CFrame + by)
		end
	end
	Workspace:BulkMoveTo(pieces, places, Enum.BulkMoveMode.FireCFrameChanged)
end

function HitPops.start()
	local pops: { [Model]: Pop } = {}

	Net.hit:connect(
		function(
			_attacker: number,
			victim: Model,
			_point: Vector3,
			damageAfter: number,
			_press: number,
			direction: Vector3,
			place: Vector3
		)
			local _, root = Bodies.living(victim)
			-- Not everything that is hit flies: a pop of Punch-a-Pop goes down, and a training dummy first only swings.
			if root == nil or root.Anchored then
				return
			end
			local impulse = KnockRules.impulse(direction, damageAfter, Config.knockback)
			local move = HitPop.move(root.Position, place, impulse, Workspace.Gravity, Config.effects)
			if move ~= nil then
				pops[victim] = { startedAt = os.clock(), move = move, done = 0 }
			end
		end
	)

	RunService.PreRender:Connect(function()
		local now = os.clock()
		for body, pop in pops do
			local share = HitPop.share(now - pop.startedAt, Config.effects)
			if body.Parent ~= nil then
				shift(body, pop.move * (share - pop.done))
			end
			pop.done = share
			if share >= 1 or body.Parent == nil then
				pops[body] = nil
			end
		end
	end)
end

return HitPops
