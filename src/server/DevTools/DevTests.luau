--[[
	The tests a developer can run from the panel, in any server they are in. They check configuration,
	assets and services, and they use the developer's own character and car.

	None of these drives a car. Driving tests exist only in the Studio test place, which adds them here
	with `register`: see docs/DEVELOPER_TOOLKIT.md.
]]

local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local ConfigValidator = require(Shared.Config.ConfigValidator)
local Constants = require(Shared.Constants)
local DrivingConfig = require(Shared.Config.DrivingConfig)
local GameConfig = require(Shared.Config.GameConfig)
local HandlingConfig = require(Shared.Config.HandlingConfig)
local ModelContract = require(Shared.Vehicles.ModelContract)
local PartConfig = require(Shared.Config.PartConfig)
local PlaytestConfig = require(Shared.Config.PlaytestConfig)
local RemoteDefinitions = require(Shared.Network.RemoteDefinitions)
local SlotConfig = require(Shared.Config.SlotConfig)
local SuspensionConfig = require(Shared.Config.SuspensionConfig)
local TestRunner = require(Shared.DevTools.TestRunner)
local ThemeConfig = require(Shared.Config.ThemeConfig)
local TuningRules = require(Shared.DevTools.TuningRules)
local Types = require(Shared.Types)
local VehicleConfig = require(Shared.Config.VehicleConfig)
local EnvironmentTools = require("./EnvironmentTools")
local ServerLog = require("./ServerLog")
local TeleportTools = require("./TeleportTools")
local VehicleService = require("../Services/VehicleService")
local VehicleTools = require("./VehicleTools")

export type Test = {
	id: string,
	name: string,
	group: string,
	run: (player: Player, test: TestRunner.Context) -> (),
}

local tests: { Test } = {}
local isRunning = false

local DevTests = {}

function DevTests.register(test: Test)
	for _, existing in tests do
		assert(existing.id ~= test.id, `Two tests are called {test.id}`)
	end
	table.insert(tests, test)
end

function DevTests.list(): { { id: string, name: string, group: string } }
	local list = {}
	for _, test in tests do
		table.insert(list, { id = test.id, name = test.name, group = test.group })
	end
	return list
end

-- Yields until the test is done. One test runs at a time, because they share the world.
function DevTests.run(player: Player, id: unknown): Types.RemoteResult<TestRunner.Result>
	local chosen: Test? = nil
	for _, test in tests do
		if test.id == id then
			chosen = test
		end
	end
	if not chosen then
		return { ok = false, error = "InvalidTest" }
	end
	if isRunning then
		return { ok = false, error = "TestIsRunning" }
	end
	isRunning = true
	local test = chosen
	local startedAt = os.clock()
	local result = TestRunner.run(
		test.id,
		function(context)
			test.run(player, context)
		end,
		os.clock,
		function()
			-- Deferred signals: give the log a moment to deliver.
			task.wait()
			local errors: { string } = {}
			for _, entry in ServerLog.since(startedAt) do
				if entry.isError then
					table.insert(errors, entry.text)
				end
			end
			return errors
		end
	)
	isRunning = false
	return { ok = true, value = result }
end

local function add(
	group: string,
	id: string,
	name: string,
	run: (player: Player, test: TestRunner.Context) -> ()
)
	DevTests.register({ id = id, name = name, group = group, run = run })
end

add("Project", "project.config", "Configuration is valid", function(_, test)
	local problems = ConfigValidator.validate(
		GameConfig,
		VehicleConfig,
		ThemeConfig,
		PartConfig,
		SlotConfig,
		SuspensionConfig,
		HandlingConfig,
		DrivingConfig,
		PlaytestConfig
	)
	test.check(#problems == 0, `no problems: {table.concat(problems, "; ")}`)
end)

add("Project", "project.assets", "Every car and part has a usable model", function(_, test)
	for id, definition in VehicleConfig do
		local model = ServerStorage.Assets.Vehicles:FindFirstChild(definition.baseModelName)
		if test.check(model ~= nil, `{id} has a model`) then
			local problems = ModelContract.check(model :: Model, definition)
			test.check(#problems == 0, `{id} follows the contract: {table.concat(problems, "; ")}`)
		end
	end
	for id in PartConfig do
		local model = ReplicatedStorage.PartModels:FindFirstChild(id)
		if test.check(model ~= nil, `{id} has a model`) then
			local problems = ModelContract.checkPart(model :: Model)
			test.check(#problems == 0, `{id} is usable: {table.concat(problems, "; ")}`)
		end
	end
end)

add("Project", "project.remotes", "Every remote exists, and no others", function(_, test)
	local folder = ReplicatedStorage:FindFirstChild(Constants.REMOTES_FOLDER_NAME)
	test.need(folder ~= nil, "the remotes folder exists")
	for name in RemoteDefinitions do
		local remote = (folder :: Instance):FindFirstChild(name)
		test.check(remote ~= nil and remote:IsA("RemoteFunction"), `{name} exists`)
	end
	for _, remote in (folder :: Instance):GetChildren() do
		test.check(RemoteDefinitions[remote.Name] ~= nil, `{remote.Name} is declared`)
	end
end)

if DrivingConfig.enabled then
	add("Garage", "garage.drive_surfaces", "Car bodies pass through ramps", function(_, test)
		test.check(
			not PhysicsService:CollisionGroupsAreCollidable("DriveSurface", "VehicleBody"),
			"the two collision groups ignore each other"
		)
		local found: { [string]: number } = {}
		for _, model in Workspace.Garage:GetDescendants() do
			local prop = model:GetAttribute("Prop")
			if model:IsA("Model") and table.find(DrivingConfig.driveOnProps, prop) then
				for _, part in model:GetDescendants() do
					if part:IsA("BasePart") and part.CollisionGroup == "DriveSurface" then
						found[prop] = (found[prop] or 0) + 1
					end
				end
			end
		end
		for _, prop in DrivingConfig.driveOnProps do
			test.check((found[prop] or 0) > 0, `{prop} has ramps marked`)
		end
	end)
end
add("Garage", "garage.doors", "Every door opens, closes and comes back", function(_, test)
	for _, state in { "closed", "open", "rest" } do
		local moved = EnvironmentTools.setDoor("all", state)
		test.need(moved.ok, `doors accept "{state}"`)
		task.wait(1.2)
		local layout = (require)(ReplicatedStorage.Garage:FindFirstChild("GarageLayout") :: any)
		for _, door in layout.doors do
			local curtain = Workspace.Garage:FindFirstChild(door.name, true)
			local bottom = math.huge
			for _, part in (curtain :: Instance):GetDescendants() do
				if part:IsA("BasePart") then
					bottom = math.min(bottom, part.Position.Y - part.Size.Y / 2)
				end
			end
			if curtain and curtain:IsA("BasePart") then
				bottom = curtain.Position.Y - curtain.Size.Y / 2
			end
			local wanted = if table.find(EnvironmentTools.listDoors(), door.name)
				then door[state]
				else door.closed
			test.check(
				math.abs(bottom - wanted) < 0.5,
				string.format(
					"%s is %s: bottom at %.1f, not %.1f",
					door.name,
					state,
					bottom,
					wanted
				)
			)
		end
	end
end)

add("Garage", "garage.prompts", "Every prompt has a text and a key", function(_, test)
	local folder = Workspace.Garage:FindFirstChild("Prompts")
	test.need(folder ~= nil, "the prompts were built")
	local count = 0
	for _, item in (folder :: Instance):GetDescendants() do
		if item:IsA("ProximityPrompt") then
			count += 1
			local isUsable = item.Enabled
				and item.ActionText ~= ""
				and item.KeyboardKeyCode ~= Enum.KeyCode.None
				and item.MaxActivationDistance > 0
			if not isUsable then
				test.check(false, `{item:GetFullName()} can be used`)
			end
		end
	end
	test.check(count > 0, `found {count} prompts`)
end)

add("Garage", "garage.teleports", "Every place can be stood on", function(player, test)
	for _, place in TeleportTools.list() do
		local moved = TeleportTools.moveCharacter(player, place.frame)
		if
			test.check(
				moved.ok,
				`{place.label} has room: {if moved.ok then "yes" else moved.error}`
			)
		then
			task.wait(0.6)
			local at = (player.Character :: Model):GetPivot().Position
			local away = (at - place.frame.Position).Magnitude
			test.check(away < 30, string.format("%s: %.0f studs away", place.label, away))
		end
	end
end)

local vehicleIds: { string } = {}
for id in VehicleConfig do
	table.insert(vehicleIds, id)
end
table.sort(vehicleIds)
for _, id in vehicleIds do
	local name = VehicleConfig[id].displayName
	add("Cars", `cars.{id}.spawn`, `{name} comes out complete`, function(player, test)
		local spawned = VehicleTools.spawn(player, id)
		test.need(spawned.ok, `it spawns: {if spawned.ok then "yes" else spawned.error}`)
		local vehicle = VehicleService.get(player)
		test.need(vehicle ~= nil and vehicle.definition.id == id, "it is the right car")
		local model = (vehicle :: VehicleService.ActiveVehicle).model
		local root = model.PrimaryPart :: BasePart
		for _, part in { "DriverSeat", "Ballast" } do
			test.check(
				(model:FindFirstChild(part) ~= nil) == DrivingConfig.enabled,
				`{part} matches driving mode`
			)
		end
		local prompt = root:FindFirstChild("DrivePrompt") :: ProximityPrompt?
		test.check(
			if DrivingConfig.enabled then prompt ~= nil and prompt.Enabled else prompt == nil,
			"drive prompt matches mode"
		)
		test.check(model:GetAttribute("OwnerUserId") == player.UserId, "it belongs to the player")
		test.check(root.Anchored, "it stands still in its bay")
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") and part ~= root and not part:IsGrounded() then
				test.check(false, `{part:GetFullName()} is attached`)
			end
		end
	end)
	if not DrivingConfig.enabled then
		continue
	end
	add("Cars", `cars.{id}.places`, `{name} fits at every place`, function(player, test)
		local spawned = VehicleTools.spawn(player, id)
		test.need(spawned.ok, "it spawns")
		for _, place in TeleportTools.list() do
			if place.allowsCar then
				local moved = TeleportTools.moveCar(player, place.frame, false)
				test.check(
					moved.ok,
					`{place.label}: {if moved.ok then "room" else (moved :: any).error}`
				)
			end
		end
	end)
end

if DrivingConfig.enabled then
	add("Cars", "cars.tuning", "Tuning changes one car and resets", function(player, test)
		local id = vehicleIds[1]
		test.need(VehicleTools.spawn(player, id).ok, "a car spawns")
		local normal = HandlingConfig[id].engine.maxSpeed
		local gravity = Workspace.Gravity
		local tuned = VehicleTools.tune(player, "topSpeed", 99)
		test.check(
			tuned.ok and tuned.value == (TuningRules.find("topSpeed") :: any).max,
			"a value past the limit is moved to the limit"
		)
		test.check(
			not VehicleTools.tune(player, "topSpeed", 0 / 0).ok,
			"a broken number is refused"
		)
		test.check(
			not VehicleTools.tune(player, "walkspeed", 1).ok,
			"an unknown setting is refused"
		)
		test.check(HandlingConfig[id].engine.maxSpeed == normal, "HandlingConfig did not change")
		VehicleTools.tune(player, "gravity", 0.5)
		test.check(math.abs(Workspace.Gravity - gravity / 2) < 0.5, "gravity halves")
		VehicleTools.resetTuning(player)
		for key, value in VehicleTools.readTuning(player) do
			test.check(value == 1, `{key} is back to normal`)
		end
	end)
end
return DevTests
