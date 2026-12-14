--[[
	Every remote in the game, declared in one place so the attack surface can be
	reviewed at a glance. The server creates one RemoteFunction per entry and nothing else.

	`burst` is how many calls a player may make at once; `perSecond` is how quickly that
	allowance refills. Calls beyond it are rejected before the handler runs.

	When adding or changing a remote, update docs/NETWORKING_SECURITY.md and increase
	Constants.PROTOCOL_VERSION.
]]

export type RemoteDefinition = {
	burst: number,
	perSecond: number,
}

local RemoteDefinitions: { [string]: RemoteDefinition } = {
	-- () -> SessionInfo. Lets the client confirm it runs the same protocol as the server.
	GetSessionInfo = { burst = 3, perSecond = 0.5 },

	-- (vehicleId: string) -> true. Replaces any vehicle the player already has out.
	SpawnVehicle = { burst = 2, perSecond = 0.5 },

	-- (build: { paint: Paint, parts: { [PartSlot]: part id } }) -> VehicleBuild.
	-- Applies the whole build to the caller's own vehicle and returns what was applied.
	SetBuild = { burst = 4, perSecond = 1 },
}

return RemoteDefinitions
