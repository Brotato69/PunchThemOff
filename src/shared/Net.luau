--!strict

-- Every message between the server and the players' screens is defined here, and nowhere else.
-- Remo creates the remotes and checks what arrives against the validators given to `remote(...)`.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remo = require(ReplicatedStorage.Packages.Remo)
local t = require(ReplicatedStorage.Packages.t)

type NetMap = {
	-- Screen -> server: "I pressed punch". Nothing else is sent: the server decides where the glove goes and what it
	-- hits, so asking is harmless.
	punch: Remo.ClientToServer<>,
	-- Server -> every other screen: this player (their id) started a punch, so their glove is drawn shooting out. The
	-- puncher's own screen already drew it when they pressed.
	punched: Remo.ServerToClient<number>,
	-- Server -> all screens: this player's glove (their id) hit this character, which was standing here.
	hit: Remo.ServerToClient<number, Model, Vector3>,
}

local Net: Remo.Remotes<NetMap> = Remo.createRemotes({
	punch = Remo.remote(),
	punched = Remo.remote(t.number),
	hit = Remo.remote(t.number, t.instanceIsA("Model"), t.Vector3),
})

return Net
