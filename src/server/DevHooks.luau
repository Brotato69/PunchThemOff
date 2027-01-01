--!strict

-- Test buttons for Roblox Studio only. They let a test (or the agent, through Studio's command bar) set off things that
-- normally only happen in a real game, such as a punch hitting a player. They live in ServerStorage, where players'
-- computers cannot reach them, and a live game never makes them.
--
-- From Studio's command bar, on the server:
--   game.ServerStorage.DevHooks.Hit:Invoke(character, direction)
--   game.ServerStorage.DevHooks.Punch:Invoke(testFighterBody)
--   game.ServerStorage.DevHooks.Damage:Invoke(body, 66)
--   game.ServerStorage.DevHooks.KnockOff:Invoke(player)
--   game.ServerStorage.DevHooks.Tune:Invoke("knockback", "side", 12)
--   game.ServerStorage.DevHooks.Coins:Invoke(player, 5000)
--   game.ServerStorage.DevHooks.Grant:Invoke(player, "glove_lava")
--   game.ServerStorage.DevHooks.NewPlayer:Invoke(player)
--   game.ServerStorage.DevHooks.GoldenDummy:Invoke()
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local DevHooks = {}

local folder: Folder? = nil

-- Adds a test button called `name` that runs `handler`. Does nothing outside Studio.
function DevHooks.add(name: string, handler: (...any) -> ...any)
	if not RunService:IsStudio() then
		return
	end
	local parent = folder
	if parent == nil then
		local created = Instance.new("Folder")
		created.Name = "DevHooks"
		created.Parent = ServerStorage
		folder = created
		parent = created
	end
	local hook = Instance.new("BindableFunction")
	hook.Name = name
	hook.OnInvoke = handler
	hook.Parent = parent
end

return DevHooks
