--!strict

-- Whether a player has switched to AFK (taken from Bombastic's AfkView). The server owns the switch and Charm Sync
-- copies it to that one player's screen, so the AFK button always shows what the server really thinks.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Charm = require(ReplicatedStorage.Packages.Charm)

export type AfkSwitch = {
	getter: () -> boolean,
	setter: (afk: boolean) -> (),
}

local AfkSwitch = {}

function AfkSwitch.new(initial: boolean): AfkSwitch
	local get, set = Charm.signal(initial)
	return {
		getter = get,
		setter = function(afk: boolean)
			set(afk)
		end,
	}
end

-- The name a player's switch is sent to their screen under. It holds their id, so nobody else's screen gets it.
function AfkSwitch.key(userId: number): string
	return `afk_{userId}`
end

return AfkSwitch
