--[[
	The lobby from the player's side: the main menu, its screens, both ways into matchmaking, and
	travel between the showroom and the garage, all through the game's own buttons and prompts.
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Buttons = require("./Buttons")

local player = Players.LocalPlayer
local SCREENS = { "Garage", "Collection", "Rankings", "Store", "Party", "Events" }

local function waitUntil(seconds: number, condition: () -> boolean): boolean
	local deadline = os.clock() + seconds
	while not condition() do
		if os.clock() > deadline then
			return false
		end
		task.wait(0.1)
	end
	return true
end

local function gui(name: string): Instance
	return player:WaitForChild("PlayerGui"):WaitForChild(name, 15) :: Instance
end

local function queueStatus(): any
	return player:GetAttribute("QueueStatus")
end

-- The text of the first shown label under `parent` that matches `pattern`.
local function findText(parent: Instance, pattern: string): string?
	for _, item in parent:GetDescendants() do
		if item:IsA("TextLabel") and Buttons.isShown(item) and string.find(item.Text, pattern) then
			return item.Text
		end
	end
	return nil
end

local function matchmakingOpen(overlay: Instance): boolean
	local root = overlay:FindFirstChild("Matchmaking", true)
	return root ~= nil and (root :: GuiObject).Visible
end

-- Joins and leaves through the open matchmaking panel, then closes it.
local function joinAndCancel(test: any, overlay: Instance)
	Buttons.press(overlay, "Find")
	test.check(
		waitUntil(5, function()
			return queueStatus() == "Queued"
		end),
		`Find Match puts the player in the queue: {queueStatus()}`
	)
	test.check(Buttons.find(overlay, "Cancel", 3) ~= nil, "Cancel Search shows while queued")
	test.check(
		findText(overlay, "^%d+ / %d+$") ~= nil,
		`the panel counts players: {findText(overlay, "/")}`
	)
	test.check(findText(overlay, "at least") ~= nil, "the panel states the minimum")
	Buttons.press(overlay, "Cancel")
	test.check(
		waitUntil(5, function()
			return queueStatus() ~= "Queued"
		end),
		"Cancel Search takes the player out of the queue"
	)
	test.check(Buttons.find(overlay, "Find", 3) ~= nil, "Find Match shows again")
	Buttons.press(overlay, "Secondary")
	test.check(
		waitUntil(2, function()
			return not matchmakingOpen(overlay)
		end),
		"Close hides the panel"
	)
end

local LobbyTests = {}

-- Every navigation entry opens its screen, and Back returns home.
function LobbyTests.menu(test: any)
	local menu = gui("LobbyMenu")
	test.need(
		Buttons.find(menu, "PlayShowdown", 10) ~= nil,
		"Play Showdown is on screen in the showroom"
	)
	test.check(findText(menu, "SHOWDOWN") ~= nil, "the brand shows")
	test.check(
		findText(menu, "LEVEL %d+") ~= nil,
		`the profile shows a level: {findText(menu, "LEVEL")}`
	)
	for _, name in SCREENS do
		Buttons.press(menu, name)
		local back = Buttons.find(menu, "Back", 3)
		test.check(back ~= nil, `{name} opens its screen`)
		if back then
			Buttons.press(menu, "Back")
			test.check(
				Buttons.find(menu, "PlayShowdown", 3) ~= nil,
				`Back from {name} returns home`
			)
		end
	end
	Buttons.press(menu, "SettingsButton")
	test.check(Buttons.find(menu, "Back", 3) ~= nil, "the settings button opens Settings")
	Buttons.press(menu, "Back")
	test.check(Buttons.find(menu, "PlayShowdown", 3) ~= nil, "Back from Settings returns home")
end

-- Play Showdown opens the panel, which joins and leaves the queue.
function LobbyTests.quickplay(test: any)
	local menu = gui("LobbyMenu")
	local overlay = gui("LobbyOverlay")
	test.need(Buttons.find(menu, "PlayShowdown", 10) ~= nil, "Play Showdown is on screen")
	Buttons.press(menu, "PlayShowdown")
	test.need(
		waitUntil(3, function()
			return matchmakingOpen(overlay)
		end),
		"Play Showdown opens the matchmaking panel"
	)
	test.check(findText(overlay, "QUICK PLAY") ~= nil, "the panel says it came from Quick Play")
	joinAndCancel(test, overlay)
end

-- The arena terminal's prompt opens the same panel, which uses the same queue.
function LobbyTests.terminal(test: any)
	local overlay = gui("LobbyOverlay")
	local showroom = Workspace:WaitForChild("Showroom", 10) :: Instance
	local prompt: ProximityPrompt? = nil
	local root = (player.Character :: Model):GetPivot().Position
	local nearest = math.huge
	for _, item in showroom:GetDescendants() do
		if item:IsA("ProximityPrompt") and item:GetAttribute("LobbyAction") == "Matchmaking" then
			local away = ((item.Parent :: BasePart).Position - root).Magnitude
			if away < nearest then
				prompt, nearest = item, away
			end
		end
	end
	test.need(prompt ~= nil, "there is a terminal prompt")
	local found = prompt :: ProximityPrompt
	-- The prompt only answers once it shows, which can take a moment.
	for _ = 1, 10 do
		found:InputHoldBegin()
		task.wait(0.1)
		found:InputHoldEnd()
		if waitUntil(1, function()
			return matchmakingOpen(overlay)
		end) then
			break
		end
	end
	test.need(
		matchmakingOpen(overlay),
		`the terminal opens the matchmaking panel ({math.floor(nearest)} studs away)`
	)
	test.check(
		findText(overlay, "ARENA TERMINAL") ~= nil,
		"the panel says it came from the terminal"
	)
	joinAndCancel(test, overlay)
end

-- Explore Lobby hands the controls back; the menu button brings the menu back.
function LobbyTests.explore(test: any)
	local menu = gui("LobbyMenu")
	local overlay = gui("LobbyOverlay")
	test.need(Buttons.find(menu, "Explore", 10) ~= nil, "Explore Lobby is on screen")
	Buttons.press(menu, "Explore")
	test.check(Buttons.find(menu, "PlayShowdown", 0.5) == nil, "the menu closes")
	test.check(Buttons.find(overlay, "MenuButton", 3) ~= nil, "a menu button shows instead")
	local camera = Workspace.CurrentCamera
	test.check(
		camera.CameraType == Enum.CameraType.Custom,
		`the camera follows the player: {camera.CameraType.Name}`
	)
	Buttons.press(overlay, "MenuButton")
	test.check(Buttons.find(menu, "PlayShowdown", 3) ~= nil, "the menu button reopens the menu")
	test.check(
		camera.CameraType == Enum.CameraType.Scriptable,
		`the menu camera frames the showroom: {camera.CameraType.Name}`
	)
end

-- My Garage takes the player to the garage, and the showroom button brings them back.
function LobbyTests.travel(test: any)
	local menu = gui("LobbyMenu")
	local overlay = gui("LobbyOverlay")
	test.need(Buttons.find(menu, "Garage", 10) ~= nil, "My Garage is on screen")
	Buttons.press(menu, "Garage")
	test.need(Buttons.find(menu, "GoToGarage", 3) ~= nil, "My Garage offers the way to the garage")
	Buttons.press(menu, "GoToGarage")
	test.check(
		Buttons.find(overlay, "ShowroomButton", 8) ~= nil,
		"the player arrives in the garage"
	)
	test.check(Buttons.find(menu, "PlayShowdown", 0.5) == nil, "the menu is closed in the garage")
	Buttons.press(overlay, "ShowroomButton")
	test.check(
		Buttons.find(menu, "PlayShowdown", 8) ~= nil,
		"back in the showroom the menu opens again"
	)
end

return LobbyTests
