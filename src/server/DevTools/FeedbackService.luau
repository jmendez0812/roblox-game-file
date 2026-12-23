--[[
	Receives playtest reports from any player, adds what the server knows, and keeps them.

	A client's part of a report is checked field by field and can still be made up. The server's part
	is measured here, so the two can be compared.
]]

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Constants = require(Shared.Constants)
local DevToolsConfig = require(Shared.Config.DevToolsConfig)
local ReportRules = require(Shared.DevTools.ReportRules)
local ReportStore = require(Shared.DevTools.ReportStore)
local TuningRules = require(Shared.DevTools.TuningRules)
local Types = require(Shared.Types)
local DevPermissions = require("./DevPermissions")
local DrivingService = require("../Services/DrivingService")
local ReportWebhook = require("./ReportWebhook")
local ServerLog = require("./ServerLog")
local ServerStats = require("./ServerStats")
local TeleportTools = require("./TeleportTools")
local VehicleService = require("../Services/VehicleService")

local STORE_NAME = "PlaytestReports_v1"
local FILTER_ATTEMPTS = 3
local CLOSE_SECONDS = 20
local UNCHECKED_TEXT = "[Roblox could not check this text, so it was not kept.]"

local limits = DevToolsConfig.report
local store: ReportStore.ReportStore
local random = Random.new()
local savesRunning = 0

local FeedbackService = {}

-- Developers read this text in the game, so Roblox's rules for showing players' text apply.
local function filter(player: Player, text: string): string
	if text == "" then
		return text
	end
	for attempt = 1, FILTER_ATTEMPTS do
		local succeeded, filtered = pcall(function()
			return TextService:FilterStringAsync(text, player.UserId)
				:GetNonChatStringForBroadcastAsync()
		end)
		if succeeded then
			return filtered
		end
		if attempt < FILTER_ATTEMPTS then
			task.wait(attempt)
		end
	end
	return UNCHECKED_TEXT
end

local function round(value: number): number
	return math.round(value * 100) / 100
end

local function yawOf(frame: CFrame): number
	return round(math.deg(math.atan2(-frame.LookVector.X, -frame.LookVector.Z)))
end

local function describeVehicle(player: Player): ReportRules.ReportVehicle?
	local vehicle = VehicleService.get(player)
	local root = vehicle and vehicle.model.PrimaryPart
	if not vehicle or not root then
		return nil
	end
	local pivot = vehicle.model:GetPivot()
	local velocity = root.AssemblyLinearVelocity
	local tuning: { string } = {}
	for name, value in vehicle.model:GetAttributes() do
		if TuningRules.isAttribute(name) then
			table.insert(tuning, `{name}={value}`)
		end
	end
	table.sort(tuning)
	return {
		id = vehicle.definition.id,
		x = round(pivot.X),
		y = round(pivot.Y),
		z = round(pivot.Z),
		yaw = yawOf(pivot),
		velocityX = round(velocity.X),
		velocityY = round(velocity.Y),
		velocityZ = round(velocity.Z),
		speed = round(velocity.Magnitude),
		upright = round(pivot.UpVector.Y),
		isDriven = DrivingService.isDriven(player),
		isAnchored = root.Anchored,
		tuning = table.concat(tuning, " "),
	}
end

-- Names of the solid things closest to the player, without floors, which are always there.
local function nearbyObjects(player: Player, position: Vector3): { string }
	local parameters = OverlapParams.new()
	local ignored: { Instance } = {}
	if player.Character then
		table.insert(ignored, player.Character)
	end
	local vehicle = VehicleService.get(player)
	if vehicle then
		table.insert(ignored, vehicle.model)
	end
	parameters.FilterDescendantsInstances = ignored
	parameters.MaxParts = 200

	local distances: { [string]: number } = {}
	for _, part in Workspace:GetPartBoundsInRadius(position, limits.nearbyRadius, parameters) do
		if part.CanCollide and part.Name ~= "Ground" and not string.find(part.Name, "^FLR_") then
			local model = part:FindFirstAncestorWhichIsA("Model")
			local isWhole = model ~= nil
				and model ~= Workspace.Garage
				and model ~= Workspace:FindFirstChild("TestTrack")
			local name = if isWhole then (model :: Model).Name else part.Name
			local away = (part.Position - position).Magnitude
			distances[name] = math.min(distances[name] or math.huge, away)
		end
	end
	local names: { string } = {}
	for name in distances do
		table.insert(names, name)
	end
	table.sort(names, function(a, b)
		return distances[a] < distances[b]
	end)
	return table.move(names, 1, limits.maxNearby, 1, {})
end

local function measure(player: Player): ReportRules.ServerDiagnostics
	local character = player.Character
	local vehicle = VehicleService.get(player)
	local frame = if character
		then character:GetPivot()
		elseif vehicle then vehicle.model:GetPivot()
		else CFrame.new()
	return {
		gameVersion = Constants.GAME_VERSION,
		placeVersion = game.PlaceVersion,
		sessionId = if game.JobId == "" then "studio" else game.JobId,
		place = TeleportTools.describe(frame.Position),
		x = round(frame.X),
		y = round(frame.Y),
		z = round(frame.Z),
		yaw = yawOf(frame),
		vehicle = describeVehicle(player),
		nearby = nearbyObjects(player, frame.Position),
		ping = round(player:GetNetworkPing() * 1000),
		heartbeat = ServerStats.heartbeat(),
		players = #Players:GetPlayers(),
		logs = ServerLog.newest(limits.maxLogLines, limits.maxLogLength),
	}
end

-- Any player may call this. RemoteDefinitions limits how often.
function FeedbackService.submit(
	player: Player,
	value: unknown
): Types.RemoteResult<{ id: string, isSaved: boolean }>
	if not DevPermissions.isOn("Feedback") then
		return { ok = false, error = "Disabled" }
	end
	local parsed = ReportRules.parse(value)
	if not parsed.ok then
		return parsed
	end
	local submission = parsed.value
	-- Before filtering, which takes a moment, so it shows where the player was when they sent it.
	local server = measure(player)
	local time = os.time()
	local description = filter(player, submission.description)
	local details = filter(player, submission.details)

	local report: ReportRules.Report = {
		summary = {
			id = ReportRules.makeId(time, function(low, high)
				return random:NextInteger(low, high)
			end),
			time = time,
			userId = player.UserId,
			userName = player.Name,
			category = submission.category,
			severity = submission.severity,
			status = "Open",
			place = server.place,
			title = ReportRules.title(description),
		},
		description = description,
		details = details,
		server = server,
		client = submission.client,
	}
	local id = report.summary.id
	store.add(report)
	print(`[Feedback] {id}: {submission.severity}, {submission.category}, at {server.place}`)

	savesRunning += 1
	local isSaved = store.save(id, 1)
	if isSaved then
		savesRunning -= 1
	else
		task.spawn(function()
			if not store.save(id, limits.saveAttempts) then
				warn(`[Feedback] {id} could not be saved. It is kept until this server closes`)
			end
			savesRunning -= 1
		end)
	end
	ReportWebhook.queue(report)
	return { ok = true, value = { id = id, isSaved = isSaved } }
end

-- The rest is for developers. DevCommands checks who is asking.

function FeedbackService.list(filterBy: ReportRules.Filter): Types.RemoteResult<any>
	local summaries, couldRead = store.list(os.time(), limits.reviewDays)
	local found: { ReportRules.Summary } = {}
	for _, summary in summaries do
		if ReportRules.matches(summary, filterBy) then
			table.insert(found, summary)
			if #found == 100 then
				break
			end
		end
	end
	return { ok = true, value = { reports = found, total = #summaries, hasSaved = couldRead } }
end

function FeedbackService.get(id: unknown): Types.RemoteResult<any>
	local report = if ReportRules.isId(id) then store.get(id :: string) else nil
	if not report then
		return { ok = false, error = "ReportNotFound" }
	end
	return {
		ok = true,
		value = {
			report = report,
			isSaved = store.isSaved(id :: string),
			webhook = ReportWebhook.status(id :: string),
		},
	}
end

function FeedbackService.setStatus(id: unknown, status: unknown): Types.RemoteResult<any>
	if not ReportRules.isId(id) then
		return { ok = false, error = "ReportNotFound" }
	end
	if not ReportRules.isChoice(ReportRules.STATUSES, status) then
		return { ok = false, error = "InvalidStatus" }
	end
	local isChanged, isSaved = store.setStatus(id :: string, status :: string)
	if not isChanged then
		return { ok = false, error = "ReportNotFound" }
	end
	return { ok = true, value = { status = status, isSaved = isSaved } }
end

function FeedbackService.start()
	-- Studio refuses this for a place that is not published. Reports then stay on this server.
	local succeeded, backend = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if not succeeded then
		print(`[Feedback] Reports are kept on this server only: {backend}`)
	end
	store = ReportStore.new(
		if succeeded then backend :: any else nil,
		limits.keptOnServer,
		function(seconds)
			task.wait(seconds)
		end
	)
	game:BindToClose(function()
		local deadline = os.clock() + CLOSE_SECONDS
		while savesRunning > 0 and os.clock() < deadline do
			task.wait(0.2)
		end
	end)
end

return FeedbackService
