--[[
	Applies a build's look to a vehicle model, and reads it back.

	The server uses this to make a change real; a client uses the same code to preview a
	change on its own screen, so a preview always matches the result.

	Fitted parts live in the model as Fitted/<slot>, where each slot folder records its part
	id. A preview uses the same layout under Preview and exists only on that client.

	Every visible part is welded to Root. Each weld is named after the part's mounting point, and its
	C0 is where the part sits at the factory ride height. Suspension presets and turning wheels only
	change C1, so they can be applied any number of times without adding up.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildRules = require("./BuildRules")
local ModelContract = require("./ModelContract")
local PaintConfig = require("../Config/PaintConfig")
local SuspensionConfig = require("../Config/SuspensionConfig")
local Types = require("../Types")
local VehicleConfig = require("../Config/VehicleConfig")

local COLOR_ATTRIBUTE = "PaintColor"
local FINISH_ATTRIBUTE = "PaintFinish"
local PART_ATTRIBUTE_PREFIX = "Part_"
local PART_ID_ATTRIBUTE = "PartId"
local SUSPENSION_ATTRIBUTE = "Suspension"
local FITTED_FOLDER = "Fitted"
local PREVIEW_FOLDER = "Preview"

-- The brake caliper steers with its wheel but does not turn.
local FIXED_WHEEL_PART = "Brake"

export type WheelWeld = {
	weld: Weld,
	wheel: string, -- the wheel attachment's name
	center: CFrame,
	lean: CFrame,
	turns: boolean,
}

local VehicleAppearance = {}

local function getPartModel(partId: string): Model
	return ReplicatedStorage.PartModels[partId]
end

local function getFolder(parent: Instance, name: string): Instance
	local existing = parent:FindFirstChild(name)
	if existing then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

local function fittedPartId(container: Instance?, slot: string): string?
	local folder = container and container:FindFirstChild(slot)
	return if folder then folder:GetAttribute(PART_ID_ATTRIBUTE) :: string? else nil
end

local function removeSlot(container: Instance?, slot: string)
	local folder = container and container:FindFirstChild(slot)
	if folder then
		folder:Destroy()
	end
end

local function setLocallyHidden(folder: Instance?, hidden: boolean)
	if not folder then
		return
	end
	for _, part in folder:GetChildren() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = if hidden then 1 else 0
		end
	end
end

-- Wheels are modelled at one size and shared between cars, so they are scaled to the car they go on.
local function wheelScale(model: Model, partModel: Model): number
	local definition = VehicleAppearance.getDefinition(model)
	local height = 0
	for _, part in partModel:GetDescendants() do
		if part:IsA("BasePart") then
			height = math.max(height, part.Size.Y)
		end
	end
	return if definition and height > 0 then definition.dimensions.wheelDiameter / height else 1
end

-- Copies a part onto each mounting point of its slot and welds it there.
local function fitPart(model: Model, container: Instance, slot: string, partId: string)
	local root = model.PrimaryPart :: BasePart
	local partModel = getPartModel(partId)
	local pivot = partModel:GetPivot()
	local scale = if slot == "Wheels" then wheelScale(model, partModel) else 1

	local folder = Instance.new("Folder")
	folder.Name = slot
	folder:SetAttribute(PART_ID_ATTRIBUTE, partId)

	for _, attachmentName in ModelContract.attachmentsFor(slot) do
		local mount = (root:FindFirstChild(attachmentName) :: Attachment).CFrame
		for _, source in partModel:GetDescendants() do
			if source:IsA("BasePart") then
				local part = source:Clone()
				local place = pivot:ToObjectSpace(source.CFrame)
				local offset = mount * (place.Rotation + place.Position * scale)
				part.Size = source.Size * scale
				part.CFrame = root.CFrame * offset

				local weld = Instance.new("Weld")
				weld.Name = attachmentName
				weld.Part0 = root
				weld.Part1 = part
				weld.C0 = offset
				weld.Parent = part
				part.Parent = folder
			end
		end
	end

	removeSlot(container, slot)
	folder.Parent = container
end

local function wheelLean(root: BasePart, name: string, camber: number): (CFrame, CFrame)
	local center = CFrame.new((root:FindFirstChild(name) :: Attachment).Position)
	return center, CFrame.Angles(0, 0, math.rad(camber) * math.sign(center.X))
end

-- Moves the body over the wheels, which stay on the ground and lean by the preset's camber.
local function applySuspension(model: Model, preset: string)
	local root = model.PrimaryPart :: BasePart
	local style = SuspensionConfig[preset]
	local bodyShift = CFrame.new(0, style.rideHeight, 0)

	local wheelShifts: { [string]: CFrame } = {}
	for _, name in ModelContract.attachmentsFor("Wheels") do
		local center, lean = wheelLean(root, name, style.camber)
		wheelShifts[name] = center * lean * center:Inverse()
	end

	for _, weld in model:GetDescendants() do
		if weld:IsA("Weld") and weld.Part0 == root then
			local shift = wheelShifts[weld.Name] or bodyShift
			-- Puts the part at shift * C0, measured from Root.
			weld.C1 = (shift * weld.C0):Inverse() * weld.C0
		end
	end
end

local function applyPaint(model: Model, paint: Types.Paint)
	local color = Color3.fromHex(paint.colorHex)
	local style = PaintConfig.finishes[paint.finish]
	local material = (Enum.Material :: any)[style.material]

	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part:HasTag(ModelContract.PAINTABLE_TAG) then
			part:SetAttribute("CoatBase", color)
			part:SetAttribute("Pearl", paint.finish == "Pearlescent")
			part.Color = color
			part.Material = material
			part.Reflectance = style.reflectance
		elseif part:IsA("MeshPart") then
			if
				part.Name == "Window"
				or (
					part.Name == "Glass"
					and (model:GetAttribute("VehicleId") or model:GetAttribute("DisplayVehicleId")) == "tuner_coupe_01"
					and part.Parent == model:FindFirstChild("Body")
				)
			then
				part.Transparency = 0.61
				part.Reflectance = 0.13
				part.Color = Color3.fromHex("233447")
			elseif part.Name == "Leather" then
				part.Material = Enum.Material.Leather
			elseif part.Name == "Brake" then
				part.Material = Enum.Material.Metal
				part.Color = Color3.fromHex("DA3528")
			elseif part.Name == "Alloy" then
				part.Reflectance = 0.24
			elseif part.Name == "Headlight" then
				part.Color = Color3.fromHex("D5EDFF")
			end
		end
	end
end

-- Makes `build` real and records it so every client can read it. Server only.
function VehicleAppearance.apply(model: Model, build: Types.VehicleBuild)
	model:AddTag("ShowdownVehicle")
	local fitted = getFolder(model, FITTED_FOLDER)
	for slot, partId in build.parts do
		if fittedPartId(fitted, slot) ~= partId then
			fitPart(model, fitted, slot, partId)
		end
		model:SetAttribute(PART_ATTRIBUTE_PREFIX .. slot, partId)
	end
	applySuspension(model, build.suspension)
	model:SetAttribute(SUSPENSION_ATTRIBUTE, build.suspension)
	applyPaint(model, build.paint)
	model:SetAttribute(COLOR_ATTRIBUTE, build.paint.colorHex)
	model:SetAttribute(FINISH_ATTRIBUTE, build.paint.finish)
end

-- Shows `build` on this client only. Passing the confirmed build removes the preview.
function VehicleAppearance.preview(model: Model, build: Types.VehicleBuild)
	local fitted = model:FindFirstChild(FITTED_FOLDER)
	if not fitted then
		return
	end

	local preview = getFolder(model, PREVIEW_FOLDER)
	for slot, partId in build.parts do
		local isReal = fittedPartId(fitted, slot) == partId
		if isReal then
			removeSlot(preview, slot)
		elseif fittedPartId(preview, slot) ~= partId then
			fitPart(model, preview, slot, partId)
		end

		setLocallyHidden(fitted:FindFirstChild(slot), not isReal)
	end
	applySuspension(model, build.suspension)
	applyPaint(model, build.paint)
end

-- Everything needed to move a car's wheels every frame. Get it again after a wheel is changed.
function VehicleAppearance.getWheelWelds(model: Model): { WheelWeld }
	local root = model.PrimaryPart :: BasePart
	local preset = SuspensionConfig[model:GetAttribute(SUSPENSION_ATTRIBUTE) :: string]
	local camber = if preset then preset.camber else 0
	local welds: { WheelWeld } = {}
	for _, name in ModelContract.attachmentsFor("Wheels") do
		local center, lean = wheelLean(root, name, camber)
		for _, weld in model:GetDescendants() do
			if weld:IsA("Weld") and weld.Name == name and weld.Part0 == root and weld.Part1 then
				table.insert(welds, {
					weld = weld,
					wheel = name,
					center = center,
					lean = lean,
					turns = weld.Part1.Name ~= FIXED_WHEEL_PART,
				})
			end
		end
	end
	return welds
end

-- Shows a wheel raised by `travel`, steered and turned, on this client only. Angles in radians.
function VehicleAppearance.poseWheel(item: WheelWeld, travel: number, steer: number, spin: number)
	local pose = item.center
		* CFrame.new(0, travel, 0)
		* CFrame.Angles(0, steer, 0)
		* item.lean
		* CFrame.Angles(if item.turns then -spin else 0, 0, 0)
		* item.center:Inverse()
	item.weld.C1 = (pose * item.weld.C0):Inverse() * item.weld.C0
end

-- The definition of a spawned vehicle, or nil if the model is not one.
function VehicleAppearance.getDefinition(model: Model): Types.VehicleDefinition?
	local vehicleId = model:GetAttribute("VehicleId") or model:GetAttribute("DisplayVehicleId")
	return if type(vehicleId) == "string" then VehicleConfig[vehicleId] else nil
end

-- The build the server last confirmed for this vehicle.
function VehicleAppearance.read(model: Model): Types.VehicleBuild?
	local definition = VehicleAppearance.getDefinition(model)
	if not definition then
		return nil
	end

	local parts = {}
	for slot in definition.stockParts do
		parts[slot] = model:GetAttribute(PART_ATTRIBUTE_PREFIX .. slot)
	end
	local result = BuildRules.parse({
		paint = {
			colorHex = model:GetAttribute(COLOR_ATTRIBUTE),
			finish = model:GetAttribute(FINISH_ATTRIBUTE),
		},
		parts = parts,
		suspension = model:GetAttribute(SUSPENSION_ATTRIBUTE),
	}, definition)
	return if result.ok then result.value else nil
end

return VehicleAppearance
