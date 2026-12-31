--!strict

-- Whom this player's punches can hit right now, as far as their own screen knows: the other fighters during a fight, and
-- their dummies in the lobby. It only serves to show a hit at the touch (see OwnHits): the server decides for itself who
-- can be hit. So whoever it is not sure about is left out, and a hit on them shows when the server says so: somebody who
-- is down (only a quick follow-up still hits them) or has only just got up, and the pops of Punch-a-Pop, which another
-- player may have hit first.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bodies = require(ReplicatedStorage.Shared.Game.Bodies)
local Damages = require(ReplicatedStorage.Shared.Game.Damages)
local KnockRules = require(ReplicatedStorage.Shared.Game.KnockRules)
local LobbyActivityRules = require(ReplicatedStorage.Shared.Game.LobbyActivityRules)
local MatchStore = require(ReplicatedStorage.Shared.Game.MatchStore)
local Phase = require(ReplicatedStorage.Shared.Game.Phase)
local Role = require(ReplicatedStorage.Shared.Game.Role)

export type Target = {
	body: Model,
	humanoid: Humanoid,
	root: BasePart,
	-- The damage it has now, in %.
	damage: number,
}

local OwnTargets = {}

-- Returns the function that lists them.
function OwnTargets.new(store: MatchStore.MatchStore, role: () -> Role.Role): () -> { Target }
	local player = Players.LocalPlayer

	local function mayHit(id: string): boolean
		if role() == Role.Fighting then
			return store.phase() == Phase.Fight and store.alive()[id] == true
		end
		return LobbyActivityRules.mayPunch(player.UserId, id)
	end

	return function(): { Target }
		local targets: { Target } = {}
		for _, body in Bodies.all() do
			local owner = Players:GetPlayerFromCharacter(body)
			local id = Damages.bodyId(body, if owner ~= nil then owner.UserId else nil)
			if owner == player or id == nil or not mayHit(id) then
				continue
			end
			local down = body:GetAttribute(KnockRules.DOWN_ATTRIBUTE) == true
			local humanoid, root = Bodies.living(body)
			if
				not down
				and body:GetAttribute(KnockRules.PROTECTED_ATTRIBUTE) ~= true
				and humanoid ~= nil
				and root ~= nil
			then
				table.insert(targets, {
					body = body,
					humanoid = humanoid,
					root = root,
					damage = store.damages()[id] or 0,
				})
			end
		end
		return targets
	end
end

return OwnTargets
