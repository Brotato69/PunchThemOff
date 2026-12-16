--!strict

-- The fight state every player's screen gets to see. The server fills it in and Charm Sync copies it to the screens
-- (see the server's and the client's Sync). Right now: everyone's damage percentage (see Damages for its rules).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Charm = require(ReplicatedStorage.Packages.Charm)
local Damages = require(script.Parent.Damages)

local FightState = {}

-- The names the pieces of state are sent under.
FightState.damagesKey = "damages"

export type FightState = {
	-- Damage percentage of every body that has some, keyed by its body id. A body that is not listed has 0%.
	damages: Charm.Getter<Damages.List>,
	setDamages: Charm.Setter<Damages.List>,
}

function FightState.new(): FightState
	local damages, setDamages = Charm.signal({} :: Damages.List)
	return {
		damages = damages,
		setDamages = setDamages,
	}
end

return FightState
