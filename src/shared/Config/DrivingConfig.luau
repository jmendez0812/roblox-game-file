--[[
	Rules for getting in and out of cars and for checking them, the same for every vehicle. How a
	car drives is in HandlingConfig. Distances are in studs and speeds in studs per second.
]]

local DrivingConfig = {
	-- Set true and restart the server to restore the test track and chassis.
	enabled = false,
	-- The prompt is shown from closer than this. The rest allows for lag.
	enterDistance = 18,
	maxExitSpeed = 20,
	-- The space between the car's side and the middle of the character getting out.
	exitGap = 2.5,
	-- Do not let an exit search treat a high barrier top as walkable ground.
	maxExitStepUp = 3,
	-- A standing character's middle above the ground, and the room it needs around that.
	standHeight = 3.2,
	standWidth = 2.6,
	standTall = 5,

	-- Keep the car server-owned long enough for its reset transform to replicate before handover.
	resetHoldBaseSeconds = 0.25,
	resetHoldPingMultiplier = 4,
	resetHoldMaxSeconds = 5,
	-- Garage furniture that cars drive onto, and how high its decks reach. See DriveSurfaces.
	driveOnProps = { "ScissorLift", "DynoBay", "AlignmentRack" },
	driveOnHeight = 2.6,
	-- Gravity here is over five times the real pull at this scale, so a lift's ramp would stop any
	-- car. At full throttle this share of the pull is cancelled, fading out by `climbAssistSpeed`
	-- so that hills on the track feel the same.
	climbAssist = 0.8,
	climbAssistSpeed = 30,

	-- How far below the car to look for ground before using the recovery area.
	resetReach = 60,
	-- Anything higher than this above the road counts as being in the way of a reset car.
	resetClearance = 1.6,
	-- A reset car may stand on a lift, but not with one side this much higher than the other.
	resetMaxLean = 0.6,
	-- How far to each side of a wheel's middle the ground must be level too.
	resetWheelMargin = 0.6,
	-- Places to try, from the car's own outward, until one is free.
	resetOffsets = {
		{ right = 0, forward = 0 },
		{ right = -5, forward = 0 },
		{ right = 5, forward = 0 },
		{ right = -10, forward = 0 },
		{ right = 10, forward = 0 },
		{ right = 0, forward = -10 },
		{ right = 0, forward = 10 },
		{ right = 0, forward = -20 },
		{ right = 0, forward = 20 },
	},

	-- An empty car is anchored once it is this slow, or after the longest time.
	parkedSpeed = 0.4,
	minSettleSeconds = 0.5,
	maxCoastSeconds = 12,

	-- How often driven cars are checked, and how many implausible moves are allowed.
	checkSeconds = 0.5,
	maxSuspicion = 3,
	-- The server allows modest physics/replication error over the car's configured top speed.
	movementSpeedFactor = 1.05,
	movementSpeedMargin = 8,
	movementDistanceSlack = 4,
	-- Vertical movement is checked separately so ramps remain usable without allowing flight.
	maxVerticalSpeed = 50,
	verticalDistanceSlack = 5,
	worldMargin = 40,

	-- Beyond this from their car, players are offered to have it returned to the garage.
	returnDistance = 60,
}

return DrivingConfig
