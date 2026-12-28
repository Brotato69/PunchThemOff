--!strict
local Contract = require(script.Parent.Contract)
local Types = require(script.Parent.Types)
local Station = {}
function Station.target(parent: Instance, name: string): Types.Target
	local model = Contract.model(parent, name)
	local hitbox = Contract.part(model, "Hitbox")
	assert(
		not hitbox.CanCollide and hitbox.Transparency == 1,
		hitbox:GetFullName() .. " must be invisible/noncollidable"
	)
	return { model = model, point = hitbox, readyAt = -math.huge, enabled = true }
end
function Station.base(model: Model, id: string, title: string, seconds: number)
	return {
		id = id,
		title = title,
		seconds = seconds,
		startButton = Station.target(model, "StartButton"),
		zone = Contract.part(model, "PlayZone"),
		scoreLabel = Contract.label(model, "ScoreText"),
		boardLabel = Contract.label(model, "LeaderboardText"),
	}
end
return Station
