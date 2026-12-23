-- Runs only in the stationary two-client test copy. Its last check disconnects one client.
local RS = game.ReplicatedStorage
local Services = game.ServerScriptService.Server.Services
local Vehicle = require(Services.VehicleService)
local Lift = require(Services.LiftService)
local Cargo = require(Services.PartsCargo)
local Appearance = require(RS.Shared.Vehicles.VehicleAppearance)
local Plan = require(RS.Shared.Config.ServicePlan)
local Harness = require("./Harness")
local function at(p, frame)
	local root = p.Character.HumanoidRootPart
	root.Anchored = true
	p.Character:PivotTo(frame)
	root.AssemblyLinearVelocity = Vector3.zero
	task.wait(0.55)
	root.Anchored = false
end
local function await(predicate, seconds)
	local deadline = os.clock() + seconds
	repeat
		task.wait(0.05)
	until predicate() or os.clock() > deadline
	return predicate()
end
return function()
	if require(RS.Shared.Config.DrivingConfig).enabled then
		return
	end
	Harness.add(
		"Hydraulics",
		"parked.lifts",
		"each chassis seats on four supports and returns to its own pad",
		function(p, test)
			for _, id in Harness.vehicles() do
				Harness.bringOut(p, test, id, false)
				local car = Vehicle.get(p)
				local rest = car.model:GetPivot()
				local slab = workspace.Garage.S1_Floors.FLR_Lobby
				local finish = game.MaterialService:FindFirstChild(slab.MaterialVariant, true)
				test.check(
					slab.Material == Enum.Material.Concrete
						and finish ~= nil
						and finish:IsA("MaterialVariant")
						and finish.Name == "GK_AeroFloor",
					id .. " concrete floor"
				)
				test.check(
					car.bay.ServiceCart.Drawer:FindFirstChild("BrushedFinish") ~= nil,
					id .. " brushed drawer"
				)
				local rig = car.bay.HydraulicLift
				at(p, rig.Console.CFrame * CFrame.new(0, 0, -3))
				test.need(Lift.toggle(p, car.bay), id .. " raised")
				task.wait()
				test.check(
					car.bay.ServiceCart.Telemetry.DiagnosticDisplay.Readout.Text == "RAISED",
					id .. " station follows lift"
				)
				local line = rig.Manifold.PressureLine
				test.check(
					line.Attachment1.Parent:IsDescendantOf(rig.Carriage)
						and rig.Carriage.TelescopingSleeve.Position.Y > rest.Y + Plan.fullHeight,
					id .. " moving hardware"
				)
				local chassis = car.model.PrimaryPart
				local bottom = chassis.Position.Y - chassis.Size.Y / 2
				local count = 0
				for _, piece in rig.Carriage:GetChildren() do
					if
						piece.Name == "Contact"
						and math.abs(piece.Position.Y + piece.Size.X / 2 - bottom) < 0.16
					then
						count += 1
					end
				end
				test.check(count == 4, id .. " contact height")
				test.need(Lift.toggle(p, car.bay), id .. " lowered")
				test.check(
					(rest.Position - car.model:GetPivot().Position).Magnitude < 0.01
						and chassis.Anchored,
					id .. " stable landing"
				)
				Vehicle.despawn(p)
				test.check(
					not rig.Console.LiftControl.Enabled and not rig:GetAttribute("OwnerUserId"),
					id .. " unassigned"
				)
			end
		end
	)
	Harness.add(
		"Hydraulics",
		"multi.lifts",
		"independent lifts, staged service, cancellation and owner departure",
		function(p, test)
			local players = Harness.players()
			local q = if p == players[1] then players[2] else players[1]
			local garage = workspace.Garage
			local n = 0
			for _, bay in garage.Bays:GetChildren() do
				local rig = bay:FindFirstChild("HydraulicLift")
				test.need(
					rig
						and rig.Console.LiftControl
						and rig.Carriage
						and rig:GetAttribute("State") == "Lowered",
					bay.Name
				)
				n += 1
			end
			test.check(n == 12, "12 stations")
			local kestrel = require(RS.Shared.Config.ImportedCars).kestrel_r
			local chassis = if kestrel then "kestrel_r" else "sports_coupe_01"
			local upgrade = if kestrel then "exhaust_kestrel_quad" else "exhaust_solvane_oval"
			local stock = if kestrel then "exhaust_kestrel_stock" else "exhaust_solvane_quad"
			test.need(
				Vehicle.spawn(p, chassis).ok and Vehicle.spawn(q, chassis).ok,
				"two assignments"
			)
			local a, b = Vehicle.get(p), Vehicle.get(q)
			local r, s = a.bay.HydraulicLift, b.bay.HydraulicLift
			local base = a.model:GetPivot()
			local parked = b.model:GetPivot()
			test.check(not Lift.toggle(p, a.bay), "out of range")
			at(p, r.Console.CFrame * CFrame.new(0, 0.1, -3))
			at(q, s.Console.CFrame * CFrame.new(0, 0.1, -3))
			test.check(not Lift.toggle(p, b.bay), "wrong bay")
			task.spawn(Lift.toggle, p, a.bay)
			task.spawn(Lift.toggle, q, b.bay)
			task.wait(0.25)
			test.need(
				r:GetAttribute("State") == "Raising" and s:GetAttribute("State") == "Raising",
				"concurrent motion"
			)
			test.check(
				not Lift.toggle(p, a.bay) and not Vehicle.spawn(p, "tuner_coupe_01").ok,
				"duplicate and swap denied"
			)
			test.check(not Vehicle.setBuild(p, Appearance.read(a.model)).ok, "build locked")
			local stable = true
			for _ = 1, 12 do
				local pose = base:ToObjectSpace(a.model:GetPivot())
				stable = stable
					and a.model.PrimaryPart.Anchored
					and math.abs(pose.Y - r:GetAttribute("Height")) < 0.02
					and math.abs(pose.X) + math.abs(pose.Z) < 0.02
					and pose.LookVector.Z < -0.999
				task.wait(0.05)
			end
			test.check(stable, "no pitch, drift or height mismatch")
			test.need(
				await(function()
					return r:GetAttribute("State") == "Raised"
						and s:GetAttribute("State") == "Raised"
				end, 4),
				"both raised"
			)
			for _, client in { p, q } do
				test.check(
					Harness.call(
						client,
						8,
						"liftView",
						a.bay.Name,
						a.model.Name,
						base.Position.Y,
						Plan.fullHeight
					) == "ok",
					"client sees raised car and deck " .. client.Name
				)
			end
			task.spawn(Lift.toggle, p, a.bay)
			task.wait(0.35)
			test.check(r:GetAttribute("State") == "Lowering", "lowering")
			Lift.reset(p)
			at(p, parked * CFrame.new(0, 3, 0))
			test.check(Lift.toggle(q, b.bay), "normal descent")
			test.check(not b.model.PrimaryPart.CanCollide, "bystander is not trapped")
			at(p, base * CFrame.new(6, 4, -7))
			test.check(
				await(function()
					return b.model.PrimaryPart.CanCollide
				end, 2),
				"collision restored when clear"
			)
			test.check(
				(a.model:GetPivot().Position - base.Position).Magnitude < 0.01
					and (b.model:GetPivot().Position - parked.Position).Magnitude < 0.01,
				"recovered at both origins"
			)
			local function pickup(owner, vehicle, id)
				at(owner, garage.PartsCounters[id].Cabinet.CFrame * CFrame.new(0, 2, -5))
				local got = Cargo.request(owner, id, vehicle.model)
				test.need(got.ok, "pickup " .. id .. " " .. tostring(got.error))
			end
			local function beside(owner, origin)
				at(owner, origin * CFrame.new(6, 4, -7))
			end
			local build = Appearance.read(a.model)
			build.paint = { colorHex = "#C8141E", finish = "Metallic" }
			if kestrel then
				build.parts.Spoiler = "spoiler_kestrel_track"
			else
				build.parts.Hood = "hood_solvane_vented"
			end
			build.parts.Wheels = "wheels_apex_five"
			build.parts.Exhaust = upgrade
			build.suspension = "Lowered"
			pickup(p, a, "Exhaust")
			beside(p, base)
			test.check(not Lift.fit(p, a.model, build).ok, "incomplete order denied")
			local exhaust = Appearance.read(a.model)
			exhaust.parts.Exhaust = upgrade
			local cancelled
			task.spawn(function()
				cancelled = Lift.fit(p, a.model, exhaust)
			end)
			task.wait(0.5)
			test.check(
				not Lift.fit(p, a.model, exhaust).ok and not Lift.fit(q, a.model, exhaust).ok,
				"simultaneous work refused"
			)
			Harness.call(p, 5, "invoke", "WorkshopCase", "Clear")
			test.need(
				await(function()
					return cancelled ~= nil
				end, 4)
					and not cancelled.ok
					and not p.Character.HumanoidRootPart.Anchored
					and a.model:GetAttribute("Part_Exhaust") == stock
					and r:GetAttribute("State") == "Lowered",
				"cancel during raise restores car and player"
			)
			for _, id in { "Paint", "Wheels", "Aero", "Suspension", "Exhaust" } do
				pickup(p, a, id)
			end
			beside(p, base)
			local result
			task.spawn(function()
				result = Lift.fit(p, a.model, build)
			end)
			local tools = {
				Paint = "SprayGun",
				Aero = "Ratchet",
				Wheels = "SocketDriver",
				Suspension = "Ratchet",
				Exhaust = "SocketDriver",
			}
			for _, step in Plan.steps(Appearance.read(a.model), build) do
				test.need(
					await(function()
						return p.Character:GetAttribute("WorkKind") == step.kind
					end, 6),
					"stage " .. step.kind
				)
				local target = p.Character:GetAttribute("WorkTarget")
				local root = p.Character.HumanoidRootPart
				local delta = target - root.Position
				test.check(
					delta.Magnitude < 5
						and delta:Dot(root.CFrame.LookVector) > 0
						and p.Character:GetAttribute("WorkMount") == step.mount,
					"aim " .. step.kind
				)
				test.check(
					math.abs(a.model:GetPivot().Y - base.Y - step.height) < 0.02,
					"working height " .. step.kind
				)
				test.check(
					Harness.call(p, 5, "workView", tools[step.kind]) == "ok",
					"held tool " .. step.kind
				)
			end
			test.need(await(function()
				return result ~= nil
			end, 7) and result.ok, "order committed")
			test.check(
				r:GetAttribute("State") == "Lowered"
					and not p.Character.HumanoidRootPart.Anchored
					and a.model:GetAttribute("Suspension") == "Lowered",
				"land and unlock"
			)
			pickup(q, b, "Exhaust")
			beside(q, parked)
			task.spawn(Lift.fit, q, b.model, exhaust)
			test.need(
				await(function()
					return q.Character:GetAttribute("WorkKind") == "Exhaust"
				end, 5),
				"remote mechanic working"
			)
			test.check(
				Harness.call(p, 5, "workView", "SocketDriver", q.Name) == "ok",
				"observer sees mechanic"
			)
			q:Kick("Lift test complete")
			test.check(
				await(function()
					return b.model.Parent == nil
						and s:GetAttribute("State") == "Lowered"
						and not b.bay:GetAttribute("OwnerUserId")
				end, 8),
				"departure releases bay"
			)
		end,
		{ mode = "multi" }
	)
end
