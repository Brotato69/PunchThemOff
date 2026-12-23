--!strict

-- Nobody climbs. Roblox lets a character climb anything it takes for a ladder, and it takes the side of a platform tile
-- for one: a fighter who went over the edge could hang there, below everyone's punches, or climb back up. Over the edge
-- is out, so climbing is switched off. (A ladder in the lobby, if there ever is one, needs it switched on there.)
--
-- Roblox keeps this switch apart on every computer, and the computer that moves a character is the one that counts. So
-- the server switches it off for every character, and each player's computer for its own.
local Climbing = {}

function Climbing.switchOff(humanoid: Humanoid)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
end

return Climbing
