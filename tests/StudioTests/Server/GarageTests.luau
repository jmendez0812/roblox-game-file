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
	for _, id in Harness.vehicles() do
		local definition = VehicleConfig[id]
		local options = { vehicle = id }

		Harness.add("Garage", `car.{id}.parts`, `{id} takes its parts`, function(player, test)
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

		Harness.add("Garage", `car.{id}.build`, `{id} is painted`, function(player, test)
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
