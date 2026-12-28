--!strict
-- Existing server systems own the gameplay; the authored world owns positions and art.
local Workspace = game:GetService("Workspace")
local GloveBayLayout = {}
export type Layout = {
	model: Model,
	spawnPad: SpawnLocation,
	spawnFrame: (number, number) -> CFrame,
	isStandingOn: (Vector3) -> boolean,
}
function GloveBayLayout.find(): Layout?
	local model = Workspace:FindFirstChild("GloveBay")
	if not model then
		return nil
	end
	assert(model:IsA("Model"), "Workspace.GloveBay must be a Model")
	local pier = model:FindFirstChild("ArrivalPier")
	assert(pier and pier:IsA("Model"), "GloveBay.ArrivalPier must be a Model")
	local pad = pier:FindFirstChild("SpawnPad")
	assert(pad and pad:IsA("SpawnLocation") and pad.Anchored, "ArrivalPier.SpawnPad must be an anchored SpawnLocation")
	local deck = pier:FindFirstChild("Deck")
	assert(
		deck and deck:IsA("BasePart") and deck.Anchored and deck.CanCollide,
		"ArrivalPier.Deck must be a solid anchored deck"
	)
	local spawnPad: SpawnLocation = pad
	return {
		model = model,
		spawnPad = spawnPad,
		spawnFrame = function(hipHeight, rootHeight)
			return spawnPad.CFrame + Vector3.yAxis * (spawnPad.Size.Y / 2 + hipHeight + rootHeight / 2 + 0.1)
		end,
		-- Fighters landing on the actual island, connecting decks, or park should be eliminated,
		-- not on an old invisible rectangle. Do not include arena or terrain water.
		isStandingOn = function(feet)
			local include: { Instance } = { model }
			local park = Workspace:FindFirstChild("PunchPark")
			if park then
				table.insert(include, park)
			end
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Include
			params.FilterDescendantsInstances = include
			params.RespectCanCollide = true
			params.IgnoreWater = true
			return Workspace:Raycast(feet + Vector3.yAxis * 3.1, -Vector3.yAxis * 6.2, params) ~= nil
		end,
	}
end
return GloveBayLayout
