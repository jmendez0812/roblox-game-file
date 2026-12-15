--[[
	Checks on a car whose movement a client controls, and the speed unit shown to players. Pure
	calculations: no Roblox services.
]]

export type Bounds = {
	minX: number,
	maxX: number,
	minY: number,
	maxY: number,
	minZ: number,
	maxZ: number,
}

-- 0.28 m per stud, and 0.44704 m/s per mile per hour.
local STUDS_PER_MILE_PER_HOUR = 0.44704 / 0.28
local DriveRules = {}

function DriveRules.toMph(studsPerSecond: number): number
	return math.abs(studsPerSecond) / STUDS_PER_MILE_PER_HOUR
end

-- Speed along the ground. Vertical speed is left out because physics pushes land once a frame, so
-- even a resting car has some when it is read between frames.
function DriveRules.groundSpeed(velocity: Vector3): number
	return math.sqrt(velocity.X ^ 2 + velocity.Z ^ 2)
end

-- A reset must replicate to the driver before their client regains physics ownership. Ping is the
-- server's round-trip estimate, so leave a margin and cap the hold against a client stalling it.
function DriveRules.resetHoldSeconds(
	networkPing: number,
	baseSeconds: number,
	pingMultiplier: number,
	maxSeconds: number
): number
	if
		not (baseSeconds >= 0 and baseSeconds < math.huge)
		or not (pingMultiplier >= 0 and pingMultiplier < math.huge)
		or not (maxSeconds >= baseSeconds and maxSeconds < math.huge)
	then
		return 0
	end

	local safePing = if networkPing >= 0 and networkPing < math.huge then networkPing else 0
	return math.clamp(baseSeconds + safePing * pingMultiplier, baseSeconds, maxSeconds)
end

-- A NaN is never inside, because every comparison with it is false.
function DriveRules.isInside(bounds: Bounds, x: number, y: number, z: number): boolean
	return x >= bounds.minX
		and x <= bounds.maxX
		and y >= bounds.minY
		and y <= bounds.maxY
		and z >= bounds.minZ
		and z <= bounds.maxZ
end

-- Checks both the sampled displacement and the owner's reported assembly speed. The server also
-- checks absolute world bounds; vertical displacement has a separate cap for ramps and falls.
function DriveRules.isPlausibleMove(
	displacement: Vector3,
	velocity: Vector3,
	seconds: number,
	maxSpeed: number,
	speedFactor: number,
	speedMargin: number,
	distanceSlack: number,
	maxVerticalSpeed: number,
	verticalDistanceSlack: number
): boolean
	if
		not (seconds > 0 and seconds < math.huge)
		or not (maxSpeed > 0 and maxSpeed < math.huge)
		or not (speedFactor >= 1 and speedFactor < math.huge)
		or not (speedMargin >= 0 and speedMargin < math.huge)
		or not (distanceSlack >= 0 and distanceSlack < math.huge)
		or not (maxVerticalSpeed > 0 and maxVerticalSpeed < math.huge)
		or not (verticalDistanceSlack >= 0 and verticalDistanceSlack < math.huge)
	then
		return false
	end

	local maxHorizontalSpeed = maxSpeed * speedFactor + speedMargin
	local horizontalDistance = math.sqrt(displacement.X ^ 2 + displacement.Z ^ 2)
	return DriveRules.groundSpeed(velocity) <= maxHorizontalSpeed
		and math.abs(velocity.Y) <= maxVerticalSpeed
		and horizontalDistance <= maxHorizontalSpeed * seconds + distanceSlack
		and math.abs(displacement.Y) <= maxVerticalSpeed * seconds + verticalDistanceSlack
end

return DriveRules
