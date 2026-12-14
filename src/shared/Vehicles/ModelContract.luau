--[[
	Checks that a vehicle or part model has the structure the game relies on, so a mistake made
	while modelling is reported by name instead of breaking customization later.

	The contract is described in docs/VEHICLE_ARCHITECTURE.md.
]]

local Types = require("../Types")

local PAINTABLE_TAG = "Paintable"
local WHEEL_ATTACHMENTS = { "FrontLeftWheel", "FrontRightWheel", "RearLeftWheel", "RearRightWheel" }

local ModelContract = {
	PAINTABLE_TAG = PAINTABLE_TAG,
}

-- Names of the attachments a part in `slot` is mounted on.
function ModelContract.attachmentsFor(slot: string): { string }
	return if slot == "Wheels" then WHEEL_ATTACHMENTS else { slot }
end

-- Attachments the model must have for the slots its definition offers.
local function requiredAttachments(definition: Types.VehicleDefinition): { string }
	local names = table.clone(WHEEL_ATTACHMENTS)
	for _, slot in definition.slots do
		if slot ~= "Wheels" then
			table.insert(names, slot)
		end
	end
	return names
end

local function checkCosmetic(part: BasePart, problems: { string })
	if part.CanCollide then
		table.insert(problems, `{part.Name} must have CanCollide off`)
	end
	if not part.Massless then
		table.insert(problems, `{part.Name} must have Massless on`)
	end
	if part.Anchored then
		table.insert(problems, `{part.Name} must have Anchored off`)
	end
end

-- Returns a list of readable problems; an empty list means the model is usable.
function ModelContract.check(model: Model, definition: Types.VehicleDefinition): { string }
	local problems: { string } = {}

	local root = model:FindFirstChild("Root")
	if not root or not root:IsA("BasePart") then
		return { "Root part is missing" }
	end
	if model.PrimaryPart ~= root then
		table.insert(problems, "PrimaryPart must be Root")
	end

	for _, name in requiredAttachments(definition) do
		local attachment = root:FindFirstChild(name)
		if not attachment or not attachment:IsA("Attachment") then
			table.insert(problems, `Root is missing the attachment {name}`)
		end
	end

	local paintableCount = 0
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") or part == root then
			continue
		end
		if part:HasTag(PAINTABLE_TAG) then
			paintableCount += 1
		end
		checkCosmetic(part, problems)
		-- Suspension moves parts through this weld. A WeldConstraint could not be adjusted.
		local weld = part:FindFirstChildWhichIsA("Weld")
		if not weld or weld.Part0 ~= root then
			table.insert(problems, `{part.Name} is not welded to Root`)
		end
	end
	if paintableCount == 0 then
		table.insert(problems, `no part has the {PAINTABLE_TAG} tag`)
	end

	return problems
end

-- Checks the model of a fittable part. It needs no welds: they are made when it is fitted.
function ModelContract.checkPart(model: Model): { string }
	local problems: { string } = {}
	local count = 0
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			count += 1
			checkCosmetic(part, problems)
		end
	end
	if count == 0 then
		table.insert(problems, "the model is empty")
	end
	return problems
end

return ModelContract
