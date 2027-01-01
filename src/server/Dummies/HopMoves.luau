--!strict

-- How a hopping dummy moves: it runs to a spot and jumps on the way, with Roblox's own standing, running and jumping
-- animations. Every avatar brings those along in its Animate script, but that script only works for players, so the
-- server plays them here, and every screen sees them.
local HopMoves = {}

export type HopMoves = {
	-- Hops to this spot on the floor.
	hop: (spot: Vector3) -> (),
	-- Goes nowhere any more: it stays here, where it lies.
	rest: (here: Vector3) -> (),
	-- Stands still from now on.
	stop: () -> (),
}

-- How fast the running animation was made for, in studs a second.
local RUN_SPEED = 16
-- Slower than this counts as standing still, in studs a second.
local STILL_SPEED = 0.5
local FADE_SECONDS = 0.15

-- One of the body's own animations ("idle", "run" or "jump"), or nil if it has none.
local function track(body: Model, animator: Animator, name: string, looped: boolean): AnimationTrack?
	local scripted = body:FindFirstChild("Animate")
	local holder = if scripted ~= nil then scripted:FindFirstChild(name) else nil
	local animation = if holder ~= nil then holder:FindFirstChildOfClass("Animation") else nil
	if animation == nil then
		return nil
	end
	local made = animator:LoadAnimation(animation)
	made.Looped = looped
	made.Priority = if name == "idle" then Enum.AnimationPriority.Idle else Enum.AnimationPriority.Movement
	return made
end

function HopMoves.new(body: Model, humanoid: Humanoid): HopMoves
	local animator = humanoid:FindFirstChildOfClass("Animator")
	local idle: AnimationTrack? = nil
	local run: AnimationTrack? = nil
	local jump: AnimationTrack? = nil
	if animator ~= nil then
		idle = track(body, animator, "idle", true)
		run = track(body, animator, "run", true)
		jump = track(body, animator, "jump", false)
	end
	if idle ~= nil then
		idle:Play()
	end
	local running = humanoid.Running:Connect(function(speed: number)
		if run == nil then
			return
		elseif speed > STILL_SPEED then
			if not run.IsPlaying then
				run:Play(FADE_SECONDS)
			end
			run:AdjustSpeed(speed / RUN_SPEED)
		elseif run.IsPlaying then
			run:Stop(FADE_SECONDS)
		end
	end)

	return {
		hop = function(spot: Vector3)
			humanoid:MoveTo(spot)
			humanoid.Jump = true
			if jump ~= nil then
				jump:Play(FADE_SECONDS)
			end
		end,
		rest = function(here: Vector3)
			humanoid:MoveTo(here)
		end,
		stop = function()
			running:Disconnect()
			if run ~= nil then
				run:Stop()
			end
		end,
	}
end

return HopMoves
