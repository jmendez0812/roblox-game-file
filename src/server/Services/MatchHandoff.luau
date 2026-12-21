-- One stage per server. The queue retains its next roster until cleanup finishes.
local Http = game:GetService("HttpService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Studio = game:GetService("RunService"):IsStudio()
local Shared = RS.Shared
local Rules = require(Shared.Matchmaking.RoundRules)
local timing = require(Shared.Config.GameConfig).phaseSeconds
local Themes = require(Shared.Config.ThemeConfig)
local Vehicles = require(Shared.Config.VehicleConfig)
local Appearance = require(Shared.Vehicles.VehicleAppearance)
local VehicleService = require("./VehicleService")
local LobbyService = require("./LobbyService")
local RemoteRegistry = require("../Network/RemoteRegistry")
local Types = require(Shared.Types)

local MatchHandoff = {}
local active: any = nil
local lastTheme = "midnight_street"

local function now(): number
	return workspace:GetServerTimeNow()
end

function MatchHandoff.busy(): boolean
	return active ~= nil
end

local function publish(round: any)
	for _, entry in round.entries do
		local player = entry.player
		if player.Parent ~= Players then
			continue
		end
		local showing = round.showing
		player:SetAttribute(
			"RoundState",
			Http:JSONEncode({
				id = round.id,
				phase = round.phase,
				deadline = round.deadline,
				theme = round.theme,
				slot = entry.slot,
				vehicle = entry.choice,
				ready = entry.ready,
				show = if showing then showing.slot else nil,
				voted = if showing then showing.votes[player] ~= nil else false,
				rows = round.rows,
				message = round.message,
				count = #round.entries,
			})
		)
	end
end

local function phase(round: any, name: string, seconds: number)
	round.phase = name
	round.deadline = now() + seconds
	for _, entry in round.entries do
		entry.player:SetAttribute("BuildDeadline", if name == "Build" then round.deadline else nil)
	end
	publish(round)
end

local function everyone(round: any, check: (any) -> boolean): boolean
	for _, entry in round.entries do
		if not check(entry) then
			return false
		end
	end
	return true
end

local function waitPhase(round: any, finished: ((any) -> boolean)?): boolean
	while true do
		if
			not everyone(round, function(e)
				return e.player.Parent == Players and not e.left
			end)
		then
			return false
		end
		if now() >= round.deadline or (finished and everyone(round, finished)) then
			return true
		end
		task.wait(0.2)
	end
end

local function action(
	player: Player,
	id: unknown,
	command: unknown,
	value: any
): Types.RemoteResult<boolean>
	local round = active
	local entry = round and round.byPlayer[player]
	if not entry or id ~= round.id or now() >= round.deadline then
		return { ok = false, error = "RoundClosed" }
	end
	if
		command == "Select"
		and round.phase == "Select"
		and not entry.choice
		and type(value) == "string"
		and Vehicles[value]
	then
		entry.choice = value
	elseif command == "Ready" and round.phase == "Build" and not entry.ready then
		entry.ready = true
		player:SetAttribute("BuildDeadline", nil)
	elseif command == "Vote" and round.phase == "Vote" then
		local target = round.showing
		local score = Rules.score(value)
		if target == entry or not score or value.slot ~= target.slot or target.votes[player] then
			return { ok = false, error = "InvalidVote" }
		end
		target.votes[player] = score
	else
		return { ok = false, error = "WrongPhase" }
	end
	publish(round)
	return { ok = true, value = true }
end

function MatchHandoff.bind()
	RemoteRegistry.bind("RoundAction", action)
	Players.PlayerRemoving:Connect(function(player)
		if active and active.byPlayer[player] then
			active.byPlayer[player].left = true
		end
	end)
end

local function play(round: any): boolean
	phase(round, "Theme", timing.themeReveal)
	if not waitPhase(round) then
		return false
	end
	phase(round, "Select", timing.vehicleSelection)
	if not waitPhase(round, function(e)
		return e.choice ~= nil
	end) then
		return false
	end
	phase(round, "Loading", 15)
	for _, entry in round.entries do
		local player = entry.player
		local current = VehicleService.get(player)
		if current then
			entry.personal = Appearance.read(current.model)
			VehicleService.despawn(player)
		end
		entry.choice = entry.choice or "tuner_coupe_01"
		entry.replaced = true
		if not VehicleService.bringOut(player, entry.choice).ok then
			round.message = "No available build bay. Please queue again."
			return false
		end
	end
	for _, entry in round.entries do
		if not LobbyService.travel(entry.player, "Garage", true).ok then
			return false
		end
	end
	phase(
		round,
		"Build",
		if Studio then timing.studioBuild else Themes[round.theme].customizationSeconds
	)
	if not waitPhase(round, function(e)
		return e.ready
	end) then
		return false
	end
	phase(round, "Locked", timing.lock)
	-- Freeze the server's last confirmed appearance, independent of client preview and streaming.
	for _, entry in round.entries do
		local vehicle = VehicleService.get(entry.player)
		if not vehicle then
			return false
		end
		local copy = vehicle.model:Clone()
		copy.Name = tostring(entry.slot)
		copy:SetAttribute("OwnerUserId", nil)
		copy.ModelStreamingMode = Enum.ModelStreamingMode.Default
		for _, part in copy:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = true
			end
		end
		copy:PivotTo(CFrame.identity)
		copy.Parent = round.stage
	end
	if not waitPhase(round) then
		return false
	end
	for _, entry in round.entries do
		round.showing = entry
		phase(round, "Showcase", timing.showcasePerVehicle)
		if not waitPhase(round) then
			return false
		end
		phase(round, "Vote", timing.votePerVehicle)
		if
			not waitPhase(round, function(e)
				return e == entry or entry.votes[e.player] ~= nil
			end)
		then
			return false
		end
	end
	round.showing = nil
	round.rows = Rules.ranking(round.entries)
	if round.rows[#round.rows].count == 0 then
		round.message = "Incomplete voting • No winner"
	end
	phase(round, "Results", timing.results)
	waitPhase(round)
	return true
end

local function restore(entry: any)
	local player = entry.player
	if player.Parent ~= Players then
		return
	end
	player:SetAttribute("BuildDeadline", nil)
	if entry.replaced then
		VehicleService.despawn(player)
		local saved = entry.personal
		if saved and VehicleService.bringOut(player, saved.vehicleId).ok then
			local vehicle = VehicleService.get(player)
			if vehicle then
				Appearance.apply(vehicle.model, saved)
			end
		end
	end
	LobbyService.travel(player, "Showroom", true)
end

function MatchHandoff.start(players: { Player })
	assert(not active, "Stage already occupied")
	local id = Http:GenerateGUID(false)
	lastTheme = if lastTheme == "clean_build" then "midnight_street" else "clean_build"
	local stage = Instance.new("Folder")
	stage.Name = id
	stage.Parent = RS
	local round: any =
		{ id = id, entries = {}, byPlayer = {}, theme = lastTheme, stage = stage, deadline = 0 }
	active = round
	for slot, player in players do
		local entry = { slot = slot, player = player, votes = {} }
		table.insert(round.entries, entry)
		round.byPlayer[player] = entry
		entry.removing = player.CharacterRemoving:Connect(function()
			entry.left = true
			round.message = "A player reset. Returning to the showroom."
		end)
		player:SetAttribute("MatchId", id)
		player:SetAttribute("QueueStatus", "MatchFound")
		player:SetAttribute("QueuedAt", nil)
	end
	task.spawn(function()
		local ok, complete = pcall(play, round)
		if not ok then
			warn("[Showdown]", complete)
		end
		if not ok or not complete then
			round.message = round.message or "Round ended early. Returning to the showroom."
			phase(round, "Cancelled", 3)
			task.wait(3)
		end
		phase(round, "Return", 5)
		for _, entry in round.entries do
			entry.removing:Disconnect()
			local restored, reason = pcall(function()
				restore(entry)
				return true
			end)
			if not restored then
				warn("[Showdown] restore", reason)
			end
			local player = entry.player
			if player.Parent == Players then
				player:SetAttribute("QueueStatus", nil)
				player:SetAttribute("MatchId", nil)
				player:SetAttribute("RoundState", nil)
			end
		end
		stage:Destroy()
		active = nil
	end)
end
return MatchHandoff
