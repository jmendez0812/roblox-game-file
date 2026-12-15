--[[
	Checks the contract rules against the real Hoshi RS model, then damages copies of it
	to confirm each rule catches its mistake.
]]

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local PartConfig = require("../../src/shared/Config/PartConfig")
local ModelContract = require("../../src/shared/Vehicles/ModelContract")
local PartRules = require("../../src/shared/Vehicles/PartRules")
local TestKit = require("../TestKit")
local VehicleConfig = require("../../src/shared/Config/VehicleConfig")

local definition = VehicleConfig.tuner_coupe_01

local function loadModel(name: string): any
	return roblox.deserializeModel(fs.readFile(`assets/Vehicles/{name}.rbxm`))[1]
end

local function problemsAfter(mutate: (model: any) -> ()): { string }
	local model = loadModel(definition.baseModelName)
	mutate(model)
	return ModelContract.check(model, definition)
end

return {
	{
		name = "every vehicle model in assets meets the contract",
		run = function()
			local checked = 0
			for _, vehicle in VehicleConfig do
				if fs.isFile(`assets/Vehicles/{vehicle.baseModelName}.rbxm`) then
					local problems = ModelContract.check(loadModel(vehicle.baseModelName), vehicle)
					TestKit.equal(table.concat(problems, "; "), "", vehicle.id)
					checked += 1
				end
			end
			TestKit.isTrue(checked > 0, "at least one model was checked")
		end,
	},
	{
		name = "body kits are saved with their pivot at the car's attachment",
		run = function()
			for id, part in PartConfig do
				if
					not table.find({ "FrontBumper", "RearBumper", "SideSkirts", "Hood" }, part.slot)
				then
					continue
				end
				local kit: any = roblox.deserializeModel(fs.readFile(`assets/Parts/{id}.rbxm`))[1]
				local pivot = kit.WorldPivotData
				assert(pivot, `{id} was saved without a pivot`)
				for _, vehicle in VehicleConfig do
					if PartRules.fits(part, vehicle) then
						local root = loadModel(vehicle.baseModelName).Root
						local mount = root.CFrame.Position + root[part.slot].CFrame.Position
						local distance = (pivot.Position - mount).Magnitude
						TestKit.isTrue(distance < 0.001, `{id} is in place on {vehicle.id}`)
					end
				end
			end
		end,
	},
	{
		name = "reports a missing slot attachment",
		run = function()
			TestKit.hasMessage(
				problemsAfter(function(model)
					model.Root.Spoiler:Destroy()
				end),
				"Spoiler"
			)
		end,
	},
	{
		name = "reports a missing wheel attachment",
		run = function()
			TestKit.hasMessage(
				problemsAfter(function(model)
					model.Root.RearLeftWheel:Destroy()
				end),
				"RearLeftWheel"
			)
		end,
	},
	{
		name = "reports a model with nothing to paint",
		run = function()
			TestKit.hasMessage(
				problemsAfter(function(model)
					for _, part in model:GetDescendants() do
						part:RemoveTag("Paintable")
					end
				end),
				"Paintable"
			)
		end,
	},
	{
		name = "reports a missing PrimaryPart",
		run = function()
			TestKit.hasMessage(
				problemsAfter(function(model)
					model.PrimaryPart = nil
				end),
				"PrimaryPart"
			)
		end,
	},
	{
		name = "reports cosmetic parts that collide, have mass, or are anchored",
		run = function()
			for _, change in { "CanCollide", "Massless", "Anchored" } do
				TestKit.hasMessage(
					problemsAfter(function(model)
						local part = model.Body:GetChildren()[1]
						part[change] = not part[change]
					end),
					change
				)
			end
		end,
	},
	{
		name = "reports parts that are not welded to the model",
		run = function()
			TestKit.hasMessage(
				problemsAfter(function(model)
					model.Body:GetChildren()[1]:ClearAllChildren()
				end),
				"not welded"
			)
		end,
	},
}
