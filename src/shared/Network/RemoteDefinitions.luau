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

	-- (vehicleId: string) -> true. Replaces any other vehicle the player has out. If it is already
	-- out, it goes back to its bay and keeps its build.
	SpawnVehicle = { burst = 2, perSecond = 0.5 },

	-- (build: { paint: Paint, parts: { [PartSlot]: part id } }) -> VehicleBuild.
	-- Applies the whole build to the caller's own vehicle and returns what was applied.
	SetBuild = { burst = 4, perSecond = 1 },
	WorkshopCase = { burst = 8, perSecond = 3 },

	-- () -> ExitSpot. Gets the caller out of their car. The server checks the caller's seat and
	-- returns a clear, server-selected place to stand. Getting in is a server-checked prompt.
	LeaveVehicle = { burst = 3, perSecond = 1 },

	-- () -> true. Puts the car the caller is driving upright and at rest.
	ResetVehicle = { burst = 2, perSecond = 0.5 },

	-- (source: QueueSource) -> true. Joins the Showdown queue. Quick Play and the arena terminal both
	-- use this; the terminal only works within reach of it.
	RoundAction = { burst = 5, perSecond = 2 },
	JoinQueue = { burst = 3, perSecond = 0.5 },

	-- () -> true. Leaves the Showdown queue.
	LeaveQueue = { burst = 3, perSecond = 0.5 },

	-- () -> PlayerProfile. Level, experience, Show Coins and match statistics of the caller.
	GetProfile = { burst = 3, perSecond = 0.5 },

	-- (destination: LobbyDestination) -> true. Moves the caller's character to the showroom or the
	-- garage. Refused while seated in a vehicle.
	Travel = { burst = 2, perSecond = 0.5 },

	-- () -> ToolkitInfo. Which developer and feedback tools to show the caller.
	GetToolkitInfo = { burst = 3, perSecond = 0.5 },

	-- (name: string, argument: table?) -> depends on the command. Refuses everyone who is not a
	-- developer, and everyone while the toolkit is off. Commands are listed in DevCommands.
	DevCommand = { burst = 20, perSecond = 8 },

	-- (report: ReportRules.Submission) -> { id, isSaved }. Any player may report a problem.
	SubmitReport = { burst = 2, perSecond = 1 / 20 },
}

return RemoteDefinitions
