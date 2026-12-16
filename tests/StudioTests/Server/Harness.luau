--[[
	What the Studio tests share: the list of tests, and calls to each player's test agent.

	Cars are driven by their driver's client, so everything that drives runs there. A call to an agent
	always ends: it answers, or the test fails when its time is up.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Server = ServerScriptService.Server
local DevTests = require(Server.DevTools.DevTests)
local TestRunner = require(ReplicatedStorage.Shared.DevTools.TestRunner)
local VehicleConfig = require(ReplicatedStorage.Shared.Config.VehicleConfig)
local VehicleService = require(Server.Services.VehicleService)
local VehicleTools = require(Server.DevTools.VehicleTools)

export type Context = TestRunner.Context
export type Run = (player: Player, test: Context) -> ()
type Test = {
	id: string,
	name: string,
	group: string,
	vehicle: string?,
	mode: string,
}
type Answer = { isDone: boolean, value: any }

-- "solo" needs one player, "multi" two. "disabled" and "broken" run in copies of the place whose
-- toolkit is switched off, or has a mistake in its configuration.
local tests: { Test } = {}
local ready: { [Player]: boolean } = {}
local waiting: { [number]: Answer } = {}
local nextCall = 0
local ask: RemoteEvent
local answered: RemoteEvent

local Harness = {}

function Harness.vehicles(): { string }
	local ids: { string } = {}
	for id in VehicleConfig do
		table.insert(ids, id)
	end
	table.sort(ids)
	return ids
end

function Harness.players(): { Player }
	local list = Players:GetPlayers()
	table.sort(list, function(a, b)
		return a.UserId > b.UserId
	end)
	return list
end

function Harness.areReady(count: number): boolean
	local found = 0
	for player in ready do
		found += if player.Parent == Players and player.Character then 1 else 0
	end
	return found >= count
end

-- Runs `action` in the player's agent and returns its answer. Fails the test if it does not come.
function Harness.call(player: Player, seconds: number, action: string, ...: any): any
	nextCall += 1
	local id = nextCall
	local answer: Answer = { isDone = false, value = nil }
	waiting[id] = answer
	ask:FireClient(player, id, action, ...)
	local deadline = os.clock() + seconds
	while not answer.isDone do
		if os.clock() > deadline then
			waiting[id] = nil
			error(`{player.Name}'s client did not finish "{action}" in {seconds} s`, 2)
		end
		task.wait()
	end
	waiting[id] = nil
	return answer.value
end

-- Runs a test that lives in the agent and adds its checks to this one.
function Harness.client(player: Player, test: Context, seconds: number, name: string, options: any?)
	local result = Harness.call(player, seconds, "test", name, options)
	for _, check in result.checks do
		test.check(check.isOk, check.text)
	end
	if result.problem then
		test.need(false, result.problem)
	end
	if result.skipped then
		test.skip(result.skipped)
	end
end

-- What the server sees when a player could not get into their car.
local function whyOutside(player: Player): string
	local character = player.Character :: any
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local car = VehicleService.get(player) :: any
	if not car or not humanoid or not humanoid.RootPart then
		return "the player can get in: they have no character or car"
	end
	local away = (humanoid.RootPart.Position - car.model:GetPivot().Position).Magnitude
	local owner = humanoid.RootPart:GetNetworkOwner()
	local seat = humanoid.SeatPart
	local seatText = if seat then `{seat:GetFullName()} held by {seat.Occupant}` else "none"
	return `the player can get in: {math.floor(away)} studs away, health {humanoid.Health}, `
		.. `seat {seatText}, state {humanoid:GetState().Name}, owner {owner}, `
		.. `driving {car.model:GetAttribute("DriverUserId")}`
end

-- Brings out a fresh, untuned car. With `isDriving` the player gets in through the car's own prompt.
function Harness.bringOut(player: Player, test: Context, vehicleId: string, isDriving: boolean)
	VehicleTools.despawn(player)
	local spawned = VehicleTools.spawn(player, vehicleId)
	test.need(spawned.ok, `{vehicleId} comes out: {if spawned.ok then "yes" else spawned.error}`)
	Harness.call(player, 10, "waitForCar", vehicleId)
	if isDriving then
		local isIn = Harness.call(player, 15, "enter") == true
		test.need(isIn, if isIn then "the player can get in" else whyOutside(player))
	end
end

local function clean(player: Player)
	Workspace.Gravity = Harness.gravity
	for _, other in Players:GetPlayers() do
		VehicleTools.despawn(other)
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		player.CharacterAdded:Wait()
		task.wait(1)
	end
end

function Harness.add(
	group: string,
	id: string,
	name: string,
	run: Run,
	options: { vehicle: string?, mode: string? }?
)
	local test: Test = {
		id = id,
		name = name,
		group = group,
		vehicle = options and options.vehicle,
		mode = (options and options.mode) or "solo",
	}
	table.insert(tests, test)
	DevTests.register({
		id = id,
		name = name,
		group = group,
		run = function(player, context)
			for _, other in Players:GetPlayers() do
				if ready[other] then
					Harness.call(other, 10, "forgetErrors")
				end
			end
			-- Errors on a client count too, even when the test itself got what it wanted. In "broken"
			-- the toolkit has to complain.
			local succeeded, problem = pcall(run, player, context)
			for _, other in Players:GetPlayers() do
				if ready[other] and test.mode ~= "broken" then
					for _, text in Harness.call(other, 10, "errors") do
						context.check(false, `{other.Name}'s client logged an error: {text}`)
					end
				end
			end
			if not succeeded then
				-- As it was: TestRunner recognises its own way of stopping a test.
				error(problem, 0)
			end
		end,
	})
end

-- The panel's own tests belong to the suite as well.
local function addBuiltIn()
	for _, test in DevTests.list() do
		table.insert(tests, {
			id = test.id,
			name = test.name,
			group = test.group,
			vehicle = string.match(test.id, "^cars%.(.+)%.%l+$"),
			mode = "solo",
		})
	end
end

-- `session.tests` is "all", a group, a vehicle id, or the start of a test's id.
function Harness.choose(session: any): { Test }
	local wanted = string.lower(session.tests)
	local chosen: { Test } = {}
	for _, test in tests do
		local isWanted = wanted == "all"
			or string.lower(test.group) == wanted
			or test.vehicle == wanted
			or string.sub(test.id, 1, #wanted) == wanted
		if isWanted and test.mode == session.name then
			table.insert(chosen, test)
		end
	end
	return chosen
end

function Harness.run(player: Player, id: string): TestRunner.Result
	clean(player)
	local result = DevTests.run(player, id)
	if not result.ok then
		error(`{id} could not run: {result.error}`)
	end
	return result.value
end

Harness.gravity = Workspace.Gravity

function Harness.start()
	addBuiltIn()
	local link = Instance.new("Folder")
	link.Name = "StudioTestLink"
	ask = Instance.new("RemoteEvent")
	ask.Name = "Ask"
	ask.Parent = link
	answered = Instance.new("RemoteEvent")
	answered.Name = "Answer"
	answered.Parent = link
	answered.OnServerEvent:Connect(function(player: Player, id: any, value: any)
		if id == "ready" then
			ready[player] = true
		elseif waiting[id] then
			waiting[id].value = value
			waiting[id].isDone = true
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		ready[player] = nil
	end)
	link.Parent = ReplicatedStorage
end

return Harness
