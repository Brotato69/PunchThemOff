--!strict

-- Knows since when each character is in the air, and how fast it jumped. A player's own computer moves their character,
-- and the server sees it move only a moment later; but Roblox tells the server almost at once that they jumped or
-- landed. PunchAim works out from this how high a jumping player holds their glove.
local Workspace = game:GetService("Workspace")

local PunchAim = require(script.Parent.PunchAim)

local Airtime = {}

type Record = { air: PunchAim.Air? }

-- Weak keys, so a removed character is forgotten by itself (Roblox ends its connection when it is destroyed).
local records: { [Humanoid]: Record } = setmetatable({}, { __mode = "k" }) :: any

-- How fast a jump goes up at first, in studs per second. Roblox measures jumps by their height or by this speed.
function Airtime.jumpSpeed(humanoid: Humanoid, gravity: number): number
	return if humanoid.UseJumpPower then humanoid.JumpPower else math.sqrt(2 * gravity * humanoid.JumpHeight)
end

-- Since when this character is in the air (os.clock()), and how fast it went up as it left the ground: 0 if it fell.
-- Nil while it stands, and the first time it is asked for.
function Airtime.of(humanoid: Humanoid): PunchAim.Air?
	local known: Record? = records[humanoid]
	if known ~= nil then
		return known.air
	end
	local record: Record = { air = nil }
	records[humanoid] = record
	humanoid.StateChanged:Connect(function(_old: Enum.HumanoidStateType, new: Enum.HumanoidStateType)
		if new == Enum.HumanoidStateType.Jumping then
			record.air = { since = os.clock(), speed = Airtime.jumpSpeed(humanoid, Workspace.Gravity) }
		elseif new ~= Enum.HumanoidStateType.Freefall then
			record.air = nil
		elseif record.air == nil then
			-- In the air without a jump: they walked off an edge, or the floor went away.
			record.air = { since = os.clock(), speed = 0 }
		end
	end)
	return nil
end

return Airtime
