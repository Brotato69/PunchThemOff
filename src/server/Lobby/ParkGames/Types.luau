--!strict
local Punches = require(script.Parent.Parent.Parent.Match.Punches)
local Types = {}
export type Round = {
	player: Player,
	character: Model,
	started: number,
	deadline: number,
	score: number,
	finish: boolean,
	data: { [string]: any },
}
export type Target = { model: Model, point: BasePart, readyAt: number, enabled: boolean }
export type Api = {
	punchFrom: (number, Model, Vector3, Vector3) -> number?,
	cancelLauncher: (number) -> (),
	bump: (Model, Vector3) -> (),
}
export type Station = {
	id: string,
	title: string,
	seconds: number,
	startButton: Target,
	zone: BasePart,
	scoreLabel: TextLabel,
	boardLabel: TextLabel,
	targets: { Target },
	start: (Round) -> (),
	hit: (Round, Model, Vector3, number) -> boolean,
	tick: (Round, number, number) -> (),
	finish: (Round, boolean) -> (),
	launcherId: number?,
	launcherHit: ((Round, Model, Vector3, Vector3) -> boolean)?,
	clash: ((Round, Punches.Clash) -> ())?,
}
return Types
