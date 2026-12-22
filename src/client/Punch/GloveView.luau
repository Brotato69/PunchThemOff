--!strict

-- Draws a glove in front of every player's character and animates it when they punch, in the glove skin and spring
-- style the player wears (test fighters wear the free defaults). A player who changes either in the Locker gets the new
-- look straight away. A glove that clashed with another springs straight back from where it is drawn. Purely for looks:
-- where the glove is drawn decides nothing (the server decides hits and clashes).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Catalogue = require(ReplicatedStorage.Shared.Game.Catalogue)
local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(ReplicatedStorage.Shared.Game.Cosmetics)
local KnockRules = require(ReplicatedStorage.Shared.Game.KnockRules)
local PunchRules = require(ReplicatedStorage.Shared.Game.PunchRules)
local GloveRig = require(script.Parent.GloveRig)

local GloveView = {}

export type GloveView = {
	-- Shoots this character's glove out now.
	punch: (character: Model) -> (),
	-- This character's glove clashed with another: it springs straight back now, from where it is drawn.
	clash: (character: Model) -> (),
	destroy: () -> (),
}

type Entry = {
	rig: GloveRig.GloveRig,
	-- The player whose character it is (nil for a test fighter), and the glove skin and spring style the rig shows.
	owner: Player?,
	gloveId: string,
	springId: string,
	punchedAt: number?,
	-- Where the punch goes, fixed when it starts (as on the server): turning while the glove is out does not swing it.
	direction: Vector3?,
	-- When the punch clashed, and how far out the glove was drawn then. Nil while it did not.
	clashedAt: number?,
	clashedFrom: number,
}

function GloveView.start(): GloveView
	local folder = Instance.new("Folder")
	folder.Name = "Gloves"
	folder.Parent = workspace
	local entries: { [Model]: Entry } = {}
	local connections: { RBXScriptConnection } = {}

	local function forget(character: Model)
		local entry = entries[character]
		if entry ~= nil then
			entry.rig.destroy()
			entries[character] = nil
		end
	end

	local function build(gloveId: string, springId: string): GloveRig.GloveRig
		return GloveRig.new(folder, Catalogue.gloveLook(gloveId), Catalogue.springLook(springId))
	end

	local function track(character: Model)
		if entries[character] == nil then
			local owner = Players:GetPlayerFromCharacter(character)
			local gloveId, springId = Cosmetics.wornBy(owner, "Glove"), Cosmetics.wornBy(owner, "Spring")
			entries[character] = {
				rig = build(gloveId, springId),
				owner = owner,
				gloveId = gloveId,
				springId = springId,
				punchedAt = nil,
				direction = nil,
				clashedAt = nil,
				clashedFrom = 0,
			}
		end
	end

	-- A player who put on another glove skin or spring style gets a new glove.
	local function restyle(entry: Entry)
		local gloveId, springId = Cosmetics.wornBy(entry.owner, "Glove"), Cosmetics.wornBy(entry.owner, "Spring")
		if gloveId ~= entry.gloveId or springId ~= entry.springId then
			entry.rig.destroy()
			entry.rig = build(gloveId, springId)
			entry.gloveId = gloveId
			entry.springId = springId
		end
	end

	local function watchPlayer(player: Player)
		table.insert(connections, player.CharacterAdded:Connect(track))
		table.insert(connections, player.CharacterRemoving:Connect(forget))
		if player.Character ~= nil then
			track(player.Character)
		end
	end

	table.insert(connections, Players.PlayerAdded:Connect(watchPlayer))
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end

	local renderName = "PunchThemOffGloves"
	-- Right after Roblox moves the characters, so the glove sticks to the body.
	RunService:BindToRenderStep(renderName, Enum.RenderPriority.Character.Value + 1, function()
		local now = os.clock()
		for character, entry in entries do
			if character.Parent == nil then
				forget(character)
				continue
			end
			restyle(entry)
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			local root = character:FindFirstChild("HumanoidRootPart")
			-- No glove on a body that is down: it would float about while the body flops around.
			local down = character:GetAttribute(KnockRules.DOWN_ATTRIBUTE) == true
			if down or humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
				entry.rig.setVisible(false)
				entry.punchedAt = nil
				entry.direction = nil
				entry.clashedAt = nil
				continue
			end
			local extension = 0
			local frame = root.CFrame
			local punchedAt = entry.punchedAt
			if punchedAt ~= nil then
				local direction = entry.direction
				if direction ~= nil then
					frame = CFrame.lookAt(root.Position, root.Position + direction)
				end
				local clashedAt = entry.clashedAt
				local over: boolean
				if clashedAt ~= nil then
					extension = PunchRules.springBack(entry.clashedFrom, now - clashedAt, Config.glove)
					over = now - clashedAt >= Config.glove.retractTime
				else
					local elapsed = now - punchedAt
					extension = PunchRules.extension(elapsed, Config.glove)
					over = elapsed >= PunchRules.duration(Config.glove)
				end
				if over then
					entry.punchedAt = nil
					entry.direction = nil
					entry.clashedAt = nil
				end
			end
			entry.rig.setVisible(true)
			entry.rig.pose(frame, extension)
		end
	end)

	return {
		punch = function(character: Model)
			track(character)
			local entry = entries[character]
			entry.punchedAt = os.clock()
			entry.clashedAt = nil
			local root = character:FindFirstChild("HumanoidRootPart")
			entry.direction = if root ~= nil and root:IsA("BasePart")
				then PunchRules.flatDirection(root.CFrame.LookVector)
				else nil
		end,
		clash = function(character: Model)
			local entry = entries[character]
			local punchedAt = if entry ~= nil then entry.punchedAt else nil
			if entry == nil or punchedAt == nil or entry.clashedAt ~= nil then
				return
			end
			local now = os.clock()
			entry.clashedFrom = PunchRules.extension(now - punchedAt, Config.glove)
			entry.clashedAt = now
		end,
		destroy = function()
			RunService:UnbindFromRenderStep(renderName)
			for _, connection in connections do
				connection:Disconnect()
			end
			folder:Destroy()
			table.clear(entries)
		end,
	}
end

return GloveView
