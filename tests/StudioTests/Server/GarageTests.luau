--[[
	Customization in the garage, for every car and every part that fits it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Harness = require("./Harness")
local Shared = ReplicatedStorage.Shared
local BuildRules = require(Shared.Vehicles.BuildRules)
local PartConfig = require(Shared.Config.PartConfig)
local PartRules = require(Shared.Vehicles.PartRules)
local RemoteDefinitions = require(Shared.Network.RemoteDefinitions)
local VehicleAppearance = require(Shared.Vehicles.VehicleAppearance)
local VehicleConfig = require(Shared.Config.VehicleConfig)
local VehicleService = require(ServerScriptService.Server.Services.VehicleService)

local COLOR = "#C81E1E"
-- How long until the game takes a full burst of build changes again. Each car's paint test sends two,
-- one car right after another, which would use up a player's allowance by the fifth car.
local BUILD_LIMIT = RemoteDefinitions.SetBuild
local BUILD_REFILL_SECONDS = BUILD_LIMIT.burst / BUILD_LIMIT.perSecond

local function modelOf(player: Player): Model
	return (VehicleService.get(player) :: VehicleService.ActiveVehicle).model
end

return function()
	if not require(ReplicatedStorage.Shared.Config.DrivingConfig).enabled then
		Harness.add(
			"Garage",
			"parked.workshop",
			"stationary cars can be customized and returned",
			function(player, test)
				test.check(workspace:FindFirstChild("TestTrack") == nil, "track is offline")
				for _, remote in { "LeaveVehicle", "ResetVehicle" } do
					local result = Harness.call(player, 10, "invoke", remote)
					test.check(
						not result.ok and result.error == "Disabled",
						remote .. " is disabled"
					)
				end
				for _, door in require(ReplicatedStorage.Garage.GarageLayout).doors do
					if
						string.find(door.name, "_TrackExit_") or string.find(door.name, "_Outer_")
					then
						local curtain = workspace.Garage:FindFirstChild(door.name, true)
						test.check(
							curtain and curtain:GetAttribute("DoorBottom") == 0,
							door.name .. " is closed"
						)
					end
				end
				for _, id in Harness.vehicles() do
					Harness.bringOut(player, test, id, false)
					local model = modelOf(player)
					test.check(
						model.PrimaryPart.Anchored
							and not model:FindFirstChildWhichIsA("Seat", true)
							and not model:FindFirstChildWhichIsA("VehicleSeat", true)
							and not model:FindFirstChild("DrivePrompt", true),
						id .. " parked without controls"
					)
					local detail = Harness.call(player, 10, "carDetails", model.Name)
					test.check(
						type(detail) == "table"
							and detail.Rotor == 4
							and detail.CaliperBridge == 4
							and detail.Vent == 96,
						id .. " wheel alignment and cosmetic isolation: " .. tostring(detail)
					)
					if id == "kestrel_r" then
						test.check(
							type(detail) == "table"
								and detail.Meshes == 35
								and detail.Optic == 2
								and detail.Valve == 4,
							"Kestrel kit, projectors and forged wheels"
						)
					elseif not require(Shared.Config.ImportedCars)[id] then
						test.check(
							type(detail) == "table"
								and detail.Optic == 2
								and detail.Display == 5
								and detail.Gauge == 2
								and detail.Shifter == 1,
							id .. " lamps and cockpit"
						)
					end
					local build = BuildRules.default(VehicleConfig[id])
					build.paint.colorHex = COLOR
					build.paint.finish = "Pearlescent"
					test.check(VehicleService.setBuild(player, build).ok, id .. " edits")
					local pearl = Harness.call(player, 10, "inspectPaint", model.Name)
					test.check(
						pearl == "ok",
						id .. " pearl shifts at grazing angle: " .. tostring(pearl)
					)
					build.paint.finish = "Matte"
					test.check(
						VehicleService.setBuild(player, build).ok
							and model.Body.Paint.Reflectance == 0
							and not model.Body.Paint:GetAttribute("Pearl"),
						id .. " matte reset"
					)

					test.check(
						VehicleService.bringOut(player, id).ok
							and VehicleAppearance.read(modelOf(player)).paint.colorHex == COLOR,
						id .. " retains paint"
					)
					VehicleService.despawn(player)
					test.check(model.Parent == nil, id .. " despawns")
				end
			end
		)
	end
	for _, id in Harness.vehicles() do
		local definition = VehicleConfig[id]
		local options = { vehicle = id }
		local prefix = if require(Shared.Config.ImportedCars)[id]
				and not require(Shared.Config.DrivingConfig).enabled
			then "parked"
			else "car"

		Harness.add("Garage", `{prefix}.{id}.parts`, `{id} takes its parts`, function(player, test)
			Harness.bringOut(player, test, id, false)
			local model = modelOf(player)
			local count = 0
			for partId, part in PartConfig do
				if
					PartRules.isCustomizable(definition, part.slot)
					and PartRules.fits(part, definition)
				then
					count += 1
					local build = BuildRules.default(definition)
					build.parts[part.slot] = partId
					local fitted = VehicleService.setBuild(player, build)
					local now = VehicleAppearance.read(model).parts[part.slot]
					test.check(
						fitted.ok and now == partId,
						`{partId} is fitted: {if fitted.ok then now else fitted.error}`
					)
				end
			end
			test.check(count > 0, `{count} parts were tried`)
			for _, suspension in definition.suspensionPresets do
				local build = BuildRules.default(definition)
				build.suspension = suspension
				test.check(VehicleService.setBuild(player, build).ok, `it can be {suspension}`)
			end
		end, options)

		Harness.add("Garage", `{prefix}.{id}.build`, `{id} is painted`, function(player, test)
			-- Each car sends two SetBuild requests, which refill at one a second. Without this
			-- wait the fifth car's request is refused as RateLimited.
			task.wait(2)
			Harness.bringOut(player, test, id, false)
			task.wait(BUILD_REFILL_SECONDS)
			local build = BuildRules.default(definition)
			build.paint.colorHex = COLOR
			local painted = Harness.call(player, 10, "invoke", "SetBuild", build)
			test.check(painted.ok, `the paint is accepted: {painted.error or "yes"}`)
			local color = VehicleAppearance.read(modelOf(player)).paint.colorHex
			test.check(string.upper(color) == COLOR, `the car is {color}`)
			build.suspension = "no_such_stance"
			local refused = Harness.call(player, 10, "invoke", "SetBuild", build)
			test.check(
				not refused.ok and refused.error == "InvalidSuspension",
				`an unknown stance is refused: {refused.error or "it was accepted"}`
			)
		end, options)
	end
end
