--!strict

-- Every message between the server and the players' screens is defined here, and nowhere else.
-- Remo creates the remotes and checks what arrives against the validators given to `remote(...)`.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remo = require(ReplicatedStorage.Packages.Remo)
local t = require(ReplicatedStorage.Packages.t)

-- One update of the game state, as CharmSync sends it: everything at once ("init"), or only what changed ("patch").
-- (Described here instead of borrowed from CharmSync, so this file does not load that package, which the tests cannot.)
export type SyncPayload = { type: "init", data: { [string]: any } } | { type: "patch", data: { [string]: any } }

type NetMap = {
	-- Screen -> server: "I am ready, start sending me the game state."
	ready: Remo.ClientToServer<>,
	-- Server -> screen: game state updates (Charm Sync payloads).
	sync: Remo.ServerToClient<{ SyncPayload }>,
	-- Screen -> server: "I pressed punch". Nothing else is sent: the server decides where the glove goes and what it
	-- hits, so asking is harmless.
	punch: Remo.ClientToServer<>,
	-- Server -> every other screen: this player (their id) started a punch, so their glove is drawn shooting out. The
	-- puncher's own screen already drew it when they pressed.
	punched: Remo.ServerToClient<number>,
	-- Server -> all screens: this player's glove (their id) hit this character, which was standing here.
	hit: Remo.ServerToClient<number, Model, Vector3>,
	-- Screen -> server: "switch me to AFK" (true) or "I want to play again" (false).
	setAfk: Remo.ClientToServer<boolean>,
	-- Screen -> server: "I was knocked out; take me back to the lobby instead of watching the rest of the fight."
	backToLobby: Remo.ClientToServer<>,
	-- Server -> one screen: your Punch Park round runs until this server time, and you have this many points so far.
	parkRound: Remo.ServerToClient<number, number>,
	-- Server -> one screen: your Punch Park round is over, with this score; your best is now this, and whether this
	-- round beat it.
	parkResult: Remo.ServerToClient<number, number, boolean>,
	-- Server -> one screen: you did nothing in a few matches in a row, so you were switched to AFK.
	afkNotice: Remo.ServerToClient<>,
	-- Server -> one screen: your saved data could not be loaded, and you are about to be sent out of the game.
	dataFailed: Remo.ServerToClient<>,
}

local Net: Remo.Remotes<NetMap> = Remo.createRemotes({
	ready = Remo.remote(),
	sync = Remo.remote(t.array(t.interface({ type = t.string, data = t.table }))),
	punch = Remo.remote(),
	punched = Remo.remote(t.number),
	hit = Remo.remote(t.number, t.instanceIsA("Model"), t.Vector3),
	setAfk = Remo.remote(t.boolean),
	backToLobby = Remo.remote(),
	parkRound = Remo.remote(t.number, t.number),
	parkResult = Remo.remote(t.number, t.number, t.boolean),
	afkNotice = Remo.remote(),
	dataFailed = Remo.remote(),
})

return Net
