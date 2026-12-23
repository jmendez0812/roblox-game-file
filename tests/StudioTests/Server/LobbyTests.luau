--[[
	The lobby in a running game: players arrive in the showroom, the featured car is only for show,
	the menu and both matchmaking entry points work, and the server refuses what it should through
	the real remotes.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Harness = require("./Harness")

-- JoinQueue allows three requests at once and refills one every two seconds.
local REFILL_SECONDS = 6.5

local function showroom(): Model
	return Workspace:WaitForChild("Showroom", 10) :: Model
end

local function isInShowroom(player: Player): boolean
	local character = player.Character
	local bounds = showroom():FindFirstChild("Bounds") :: BasePart
	if not character then
		return false
	end
	local point = bounds.CFrame:PointToObjectSpace(character:GetPivot().Position)
	local half = bounds.Size / 2
	return math.abs(point.X) <= half.X
		and math.abs(point.Y) <= half.Y
		and math.abs(point.Z) <= half.Z
end

local function standAt(player: Player, frame: CFrame)
	local character = player.Character :: Model
	character:PivotTo(frame)
	task.wait(0.8)
end

-- Garage first, then the showroom, so the client sees an arrival and opens its menu at Home.
local function arriveInShowroom(player: Player)
	local garageSpawn = (Workspace:FindFirstChild("Garage") :: any).Spawn :: BasePart
	standAt(player, garageSpawn.CFrame + Vector3.new(0, 4, 0))
	local spawn = showroom():FindFirstChild("Spawn") :: BasePart
	standAt(player, spawn.CFrame + Vector3.new(0, 4, 0))
end

local function queueCount(): number
	return (ReplicatedStorage:FindFirstChild("MatchmakingState") :: Instance):GetAttribute(
			"Queued"
		) :: number
end

local function startsAt(): number?
	return (ReplicatedStorage:FindFirstChild("MatchmakingState") :: Instance):GetAttribute(
		"StartsAt"
	) :: number?
end

local function add(id: string, name: string, run: Harness.Run)
	Harness.add("Lobby", `lobby.{id}`, name, run)
end

return function()
	Harness.add(
		"Lobby",
		"multi.round",
		"two players build, showcase, rate and requeue",
		function(_, test)
			local http = game:GetService("HttpService")
			local everyone = Players:GetPlayers()
			local function snapshot()
				return http:JSONDecode(everyone[1]:GetAttribute("RoundState") or "{}")
			end
			local function waitFor(name, slot)
				local deadline = os.clock() + 45
				repeat
					local data = snapshot()
					if data.phase == name and (not slot or data.show == slot) then
						task.wait(0.65)
						test.check(true, name)
						return data
					end
					task.wait(0.15)
				until os.clock() > deadline
				test.need(false, `Expected {name}, saw {snapshot().phase}`)
			end
			local function press(p, names)
				local result = Harness.call(p, 20, "roundButtons", names)
				test.need(
					result == "ok",
					p.Name .. " " .. table.concat(names, ", ") .. " " .. tostring(result)
				)
			end
			for attempt = 1, 3 do
				for _, p in everyone do
					press(p, { "PlayShowdown", "Find" })
				end
				waitFor("Theme")
				waitFor("Select")
				local kestrel = attempt == 2
					and require(ReplicatedStorage.Shared.Config.ImportedCars).kestrel_r
				press(
					everyone[1],
					{ if kestrel then "Select_kestrel_r" else "Select_tuner_coupe_01" }
				)
				press(everyone[2], { "Select_sports_coupe_01" })
				local intro = waitFor("Intro")
				local function view(i)
					return Harness.call(everyone[i], 4, "broadcastView")
				end
				local opening = view(1)
				test.check(
					opening.second
						and opening.lights == 2
						and opening.parts < 130
						and opening.level > 1100,
					"opening pair and stage budget"
				)
				if attempt == 1 then
					press(everyone[1], { "SkipShot" })
					task.wait(0.5)
					test.check(view(1).skip and not view(2).skip, "local skip only")
				end
				local function sample(seconds)
					task.wait(math.max(0, intro.started + seconds - workspace:GetServerTimeNow()))
					return view(2)
				end
				local first = sample(2.7)
				local second = sample(4.95)
				test.check(first.shot == "Reveal1" and second.shot == "Reveal2", "both solo shots")
				test.check(
					first.sound and second.brightness > 0 and first.level ~= second.level,
					"moving camera, live ambience and spotlights"
				)
				test.check(sample(6.7).shot == "Grid", "final comparison")
				waitFor("Build")
				test.check(view(1).clean, "intro cleanup")
				for i, p in everyone do
					press(
						p,
						if i == 1
							then { "Redline", "Pearlescent", "LockBuild" }
							else { "Sunburst", "Exhaust", "exhaust_solvane_oval", "LockBuild" }
					)
				end
				for i = 1, 2 do
					local show = waitFor("Showcase", i)
					local model = ReplicatedStorage:FindFirstChild(show.id)
						:FindFirstChild(tostring(i))
					test.check(
						model:GetAttribute("PaintColor")
							== (if i == 1 then "#C8141E" else "#F5B81C"),
						"locked paint"
					)
					if i == 1 then
						if kestrel then
							test.check(
								model:GetAttribute("Part_Wheels") == "wheels_kestrel_stock",
								"Kestrel on stage"
							)
						end
						test.check(
							model:GetAttribute("PaintFinish") == "Pearlescent"
								and model.Body.Paint:GetAttribute("Pearl") == true,
							"pearl replicated onto locked build"
						)
					end
					if i == 2 then
						task.wait(math.max(0, show.started + 2.5 - Workspace:GetServerTimeNow()))
						local cut = view(1)
						test.check(
							cut.detail == "Twin Oval" and cut.shot == "Detail2/1",
							"fitted exhaust close-up"
						)
					end
					waitFor("Vote", i)
					local bad = Harness.call(
						everyone[i],
						10,
						"invoke",
						"RoundAction",
						show.id,
						"Vote",
						{ slot = i, style = 5, theme = 5, creativity = 5 }
					)
					test.check(not bad.ok, "self vote refused")
					press(everyone[3 - i], {
						"Entry",
						if i == 1 or attempt == 3 then "style5" else "style3",
						"theme4",
						"creativity4",
						"SubmitVote",
					})
				end
				local results = waitFor("Results")
				test.check(
					not Workspace.Garage:GetAttribute("FinishesLoading"),
					"garage finishes restored"
				)
				test.check(
					results.rows[1].score == 440
						and string.find(results.rows[1].breakdown, "Style 5.0", 1, true) ~= nil
						and results.rows[2].score == (if attempt == 3 then 440 else 360),
					"weighted results"
				)
				task.wait(2.8)
				local final = view(1)
				test.check(
					final.shot == "Verdict"
						and final.second
						and final.heading
							== (if attempt == 3
								then "SHARED FIRST PLACE"
								else results.rows[1].name .. " wins"),
					"correct winner or shared podium"
				)
				task.wait(11.2)
				local returned = view(1)
				test.check(
					returned.clean and returned.level < 1100,
					"stage released and lobby camera restored"
				)
				for _, p in everyone do
					test.check(not p:GetAttribute("MatchId") and isInShowroom(p), "back to lobby")
				end
				test.check(
					ReplicatedStorage:FindFirstChild(results.id) == nil,
					`stage {attempt} cleared`
				)
			end
		end,
		{ mode = "multi" }
	)
	Harness.add(
		"Lobby",
		"multi.broadcast",
		"spectator follows server time and leaves safely on disconnect",
		function(_, test)
			local players = Harness.players()
			test.need(#players == 3, "three clients connected")
			local a, b, observer = players[1], players[2], players[3]
			local handoff = require(game.ServerScriptService.Server.Services.MatchHandoff)
			handoff.start({ a, b })
			local function press(who, names)
				local result = Harness.call(who, 15, "roundButtons", names)
				test.need(result == "ok", tostring(result))
			end
			local function view(who)
				return Harness.call(who, 4, "broadcastView")
			end
			press(a, { "Select_sports_coupe_01" })
			press(b, { "Select_tuner_coupe_01" })
			press(observer, { "WatchShow" })
			local feed = game.HttpService:JSONDecode(ReplicatedStorage:GetAttribute("ShowdownLive"))
			task.wait(math.max(0, feed.started + 2.5 - workspace:GetServerTimeNow()))
			local guest = view(observer)
			test.check(
				guest.shot == view(a).shot and guest.second and not guest.vote,
				"joined in sync"
			)
			local denied = Harness.call(observer, 4, "invoke", "RoundAction", feed.id, "Ready")
			test.check(not denied.ok, "viewer cannot act")
			press(observer, { "LeaveShow" })
			test.check(view(observer).clean, "leave clears stage")
			press(observer, { "WatchShow" })
			task.wait(0.5)
			test.need(view(observer).second, "rejoined")
			b:Kick("Studio presentation disconnect check")
			local deadline = os.clock() + 12
			while handoff.busy() and os.clock() < deadline do
				task.wait(0.2)
			end
			test.check(
				not handoff.busy() and not ReplicatedStorage:GetAttribute("ShowdownLive"),
				"stage released"
			)
			for _, who in { a, observer } do
				local result = view(who)
				test.check(
					result.clean and result.level < 1100 and not who:GetAttribute("MatchId"),
					"camera recovered"
				)
			end
		end,
		{ mode = "broadcast" }
	)
	add(
		"arrival",
		"players arrive in the showroom, next to a car that is only for show",
		function(player, test)
			local garageSpawn = (Workspace:FindFirstChild("Garage") :: any).Spawn :: SpawnLocation
			test.check(not garageSpawn.Enabled, "the garage spawn is off while there is a showroom")
			player:LoadCharacter()
			test.need(player.Character ~= nil, "the player respawns")
			task.wait(1)
			test.check(isInShowroom(player), "a new character starts in the showroom")

			local display = showroom():FindFirstChild("Display") :: Instance
			local car = display:FindFirstChild("FeaturedCar")
			test.need(
				car ~= nil and car:IsA("Model"),
				"the featured car is on the display platform"
			)
			local loose, seats = 0, 0
			for _, item in (car :: Model):GetDescendants() do
				if item:IsA("Seat") or item:IsA("VehicleSeat") or item:IsA("ProximityPrompt") then
					seats += 1
				elseif item:IsA("BasePart") and (not item.Anchored or item.CanCollide) then
					loose += 1
				end
			end
			test.check(
				seats == 0,
				`nobody can sit in or use the display car: {seats} seats or prompts`
			)
			test.check(
				loose == 0,
				`the display car is anchored and does not collide: {loose} parts are not`
			)
			test.check(
				(car :: Model):GetAttribute("DisplayVehicleId") ~= nil,
				"the display car says which car it is"
			)
		end
	)

	add("menu", "every main menu screen opens and returns home", function(player, test)
		arriveInShowroom(player)
		Harness.client(player, test, 60, "lobby.menu")
	end)

	add("quickplay", "Play Showdown joins and leaves the queue", function(player, test)
		task.wait(REFILL_SECONDS)
		arriveInShowroom(player)
		Harness.client(player, test, 40, "lobby.quickplay")
		test.check(queueCount() == 0, `the queue is empty again: {queueCount()}`)
	end)

	add("terminal", "the arena terminal opens the same queue", function(player, test)
		task.wait(REFILL_SECONDS)
		arriveInShowroom(player)
		local screen = CollectionService:GetTagged("ShowdownTerminal")[1] :: BasePart
		test.need(screen ~= nil, "there is a terminal")
		-- In front of the screen, which faces into the room.
		local spot = screen.Position + screen.CFrame.LookVector * -5 + Vector3.new(0, -2, 0)
		standAt(
			player,
			CFrame.lookAt(spot, Vector3.new(screen.Position.X, spot.Y, screen.Position.Z))
		)
		Harness.client(player, test, 40, "lobby.terminal")
		test.check(queueCount() == 0, `the queue is empty again: {queueCount()}`)
	end)

	add(
		"explore",
		"Explore Lobby hands back the controls and the menu button brings it back",
		function(player, test)
			arriveInShowroom(player)
			Harness.client(player, test, 30, "lobby.explore")
		end
	)

	add(
		"shoprun",
		"practice pickups, cancellation and installation at the owned bay",
		function(player, test)
			local function press(names)
				local result = Harness.call(player, 20, "roundButtons", names)
				test.need(result == "ok", table.concat(names, ", ") .. " " .. tostring(result))
				task.wait(0.5)
			end
			local garage = Workspace.Garage
			standAt(player, garage.Spawn.CFrame + Vector3.yAxis * 4)
			local spawn = Harness.call(player, 10, "invoke", "SpawnVehicle", "sports_coupe_01")
			test.need(spawn.ok, "spawned practice car")
			task.wait(1)
			local car = Workspace.Vehicles:FindFirstChildOfClass("Model") :: Model
			local bay = nil
			for _, pad in garage.Bays:GetChildren() do
				if pad:GetAttribute("OwnerUserId") == player.UserId then
					bay = pad
				end
			end
			test.need(
				bay and bay:FindFirstChild("ServiceCart") and car:GetAttribute("BayNumber") > 0,
				"personal bay and workshop tools"
			)
			local kit = bay.ServiceCart
			test.check(
				kit.Telemetry.DiagnosticDisplay.Readout.Text == "LOWERED",
				"diagnostics online"
			)
			test.check(
				kit.TaskLight.SurfaceLight.Enabled
					and kit.AntiFatigue.Material == Enum.Material.Rubber,
				"bay lighting and floor"
			)
			local clear = true
			for _, p in kit:GetChildren() do
				if
					p:IsA("BasePart")
					and (not p.Anchored or p.CanCollide or p.CanQuery or p.CanTouch)
				then
					clear = false
				end
			end
			test.check(clear, "clear service area")
			local denied = Harness.call(player, 10, "invoke", "WorkshopCase", "Fit")
			test.check(not denied.ok, "cannot start work without cases")
			local before = car:GetAttribute("PaintColor")
			local far = Harness.call(player, 10, "invoke", "WorkshopCase", "Exhaust")
			test.check(not far.ok, "no remote pickups")
			press({ "EquipTablet", "TabletAction", "Redline", "ShopRun", "CancelRun" })
			test.check(car:GetAttribute("PaintColor") == before, "cancellation keeps paint")
			press({ "MainAction", "Redline", "Exhaust", "exhaust_solvane_oval", "ShopRun" })
			press({ "MainAction" })
			test.check(car:GetAttribute("PaintColor") == before, "distant click does not install")
			local desk = garage.PartsCounters.Paint.Cabinet
			standAt(player, desk.CFrame * CFrame.new(0, 2, -5))
			press({ "MainAction" })
			test.check(car:GetAttribute("PaintColor") == before, "collection waits for return")
			local cargo = player.Character:FindFirstChild("WorkshopCargo")
			test.need(cargo and cargo:FindFirstChild("Paint") ~= nil, "paint box attached")
			press({ "EquipTablet", "CloseOrder" })
			standAt(player, garage.PartsCounters.Exhaust.Cabinet.CFrame * CFrame.new(0, 2, -5))
			press({ "MainAction" })
			test.check(
				car:GetAttribute("Part_Exhaust") == "exhaust_solvane_quad",
				"pickup leaves stock exhaust on server"
			)
			test.check(
				cargo:FindFirstChild("Exhaust") ~= nil and #cargo:GetChildren() == 2,
				"two cases carried"
			)
			standAt(player, car:GetPivot() * CFrame.new(0, 4, -10))
			press({ "WatchFit" })
			test.check(not player.Character:FindFirstChild("WorkshopCargo"), "all cases removed")
			test.check(
				car:GetAttribute("PaintColor") == "#C8141E",
				"one installation applies the order"
			)
			test.check(
				car:GetAttribute("Part_Exhaust") == "exhaust_solvane_oval",
				"paint and exhaust installed together"
			)
			arriveInShowroom(player)
		end
	)
	add("travel", "My Garage takes the player to the garage and back", function(player, test)
		task.wait(REFILL_SECONDS)
		arriveInShowroom(player)
		Harness.client(player, test, 40, "lobby.travel")
		test.check(isInShowroom(player), "the player ends in the showroom")
	end)

	add("rules", "the server refuses queue and travel requests it should", function(player, test)
		task.wait(REFILL_SECONDS)
		arriveInShowroom(player)
		local function invoke(name: string, ...: any): any
			return Harness.call(player, 15, "invoke", name, ...)
		end

		local joined = invoke("JoinQueue", "QuickPlay")
		test.need(joined.ok, `Quick Play joins: {joined.error or "yes"}`)
		test.check(
			player:GetAttribute("QueueStatus") == "Queued",
			"the server marks the player as queued"
		)
		test.check(queueCount() == 1, `the queue counts one player: {queueCount()}`)
		test.check(startsAt() == nil, "no countdown with fewer players than the minimum")
		local again = invoke("JoinQueue", "QuickPlay")
		test.check(
			not again.ok and again.error == "AlreadyQueued",
			`a second join is refused: {again.error}`
		)
		local bogus = invoke("JoinQueue", "Ranked")
		test.check(
			not bogus.ok and bogus.error == "InvalidSource",
			`an unknown source is refused: {bogus.error}`
		)
		local left = invoke("LeaveQueue")
		test.check(left.ok, `leaving works: {left.error or "yes"}`)
		local leftAgain = invoke("LeaveQueue")
		test.check(
			not leftAgain.ok and leftAgain.error == "NotQueued",
			`leaving twice is refused: {leftAgain.error}`
		)

		task.wait(REFILL_SECONDS)
		local wrongType = invoke("JoinQueue", 42)
		test.check(
			not wrongType.ok and wrongType.error == "InvalidSource",
			`a number is refused: {wrongType.error}`
		)
		-- The spawn is far from both terminals.
		local spawn = showroom():FindFirstChild("Spawn") :: BasePart
		standAt(player, spawn.CFrame + Vector3.new(0, 4, 0))
		local far = invoke("JoinQueue", "Terminal")
		test.check(
			not far.ok and far.error == "TooFar",
			`the terminal needs the player beside it: {far.error}`
		)
		invoke("JoinQueue", { "QuickPlay" })
		local limited = invoke("JoinQueue", "QuickPlay")
		test.check(
			not limited.ok and limited.error == "RateLimited",
			`a fourth request at once is rate limited: {limited.error or "accepted"}`
		)
		if player:GetAttribute("QueueStatus") == "Queued" then
			invoke("LeaveQueue")
		end

		local nowhere = invoke("Travel", "Moon")
		test.check(
			not nowhere.ok and nowhere.error == "InvalidDestination",
			`unknown places: {nowhere.error}`
		)
		local profile = invoke("GetProfile")
		test.need(profile.ok, `the profile loads: {profile.error or "yes"}`)
		test.check(profile.value.isSaved == false, "the profile says it is not saved")
		test.check(profile.value.matchesPlayed == 0, "a new player has played no matches")
		test.check(profile.value.level >= 1, `levels start at 1: {profile.value.level}`)
	end)

	Harness.add(
		"Lobby",
		"multi.lobby.queue",
		"two players are counted in one queue",
		function(_player, test)
			task.wait(REFILL_SECONDS)
			local everyone = Players:GetPlayers()
			test.need(#everyone >= 2, "two players are here")
			for _, each in everyone do
				local joined = Harness.call(each, 15, "invoke", "JoinQueue", "QuickPlay")
				test.check(joined.ok, `{each.Name} joins: {joined.error or "yes"}`)
			end
			test.check(queueCount() == #everyone, `the queue counts both: {queueCount()}`)
			task.wait(0.5)
			test.check(startsAt() ~= nil, "two players start the Studio countdown")
			for _, each in everyone do
				Harness.call(each, 15, "invoke", "LeaveQueue")
			end
			test.check(queueCount() == 0, `the queue is empty again: {queueCount()}`)
		end,
		{ mode = "multi" }
	)
end
