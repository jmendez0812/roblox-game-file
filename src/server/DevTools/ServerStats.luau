--[[
	Measurements only the server can make. Everything here comes from the engine's own counters. The
	engine offers scripts no CPU percentage, and no count of what is streamed in on a client, so those
	are not reported.
]]

local Players = game:GetService("Players")
local Stats = game:GetService("Stats")
local Workspace = game:GetService("Workspace")

export type Readings = { [string]: number }

local ServerStats = {}

local partCount, meshCount = 0, 0
local countedAt = -math.huge
local RECOUNT_SECONDS = 10

-- Walking the whole world is slow, so it is done rarely and only while someone is looking.
local function countParts()
	if os.clock() - countedAt < RECOUNT_SECONDS then
		return
	end
	countedAt = os.clock()
	partCount, meshCount = 0, 0
	for _, item in Workspace:GetDescendants() do
		if item:IsA("BasePart") then
			partCount += 1
			if item:IsA("MeshPart") then
				meshCount += 1
			end
		end
	end
end

local function round(value: number): number
	return math.round(value * 100) / 100
end

function ServerStats.heartbeat(): number
	return round(Workspace:GetRealPhysicsFPS())
end

function ServerStats.read(player: Player): Readings
	countParts()
	return {
		-- Steps per second. 60 is full speed.
		physicsFps = ServerStats.heartbeat(),
		heartbeatMs = round(Stats.HeartbeatTime * 1000),
		physicsMs = round(Stats.PhysicsStepTime * 1000),
		pingMs = round(player:GetNetworkPing() * 1000),
		memoryMb = round(Stats:GetTotalMemoryUsageMb()),
		instances = Stats.InstanceCount,
		parts = partCount,
		meshParts = meshCount,
		movingParts = Stats.MovingPrimitivesCount,
		contacts = Stats.ContactsCount,
		sendKbps = round(Stats.DataSendKbps + Stats.PhysicsSendKbps),
		receiveKbps = round(Stats.DataReceiveKbps + Stats.PhysicsReceiveKbps),
		vehicles = #Workspace.Vehicles:GetChildren(),
		players = #Players:GetPlayers(),
		uptime = math.round(Workspace.DistributedGameTime),
	}
end

return ServerStats
