--[[
	Applies a build's look to a vehicle model, and reads it back.

	The server uses this to make a change real; a client uses the same code to preview a
	change on its own screen, so a preview always matches the result.
]]

local ModelContract = require("./ModelContract")
local PaintConfig = require("../Config/PaintConfig")
local PaintRules = require("./PaintRules")
local Types = require("../Types")

local COLOR_ATTRIBUTE = "PaintColor"
local FINISH_ATTRIBUTE = "PaintFinish"

local VehicleAppearance = {}

function VehicleAppearance.applyPaint(model: Model, paint: Types.Paint)
	local color = Color3.fromHex(paint.colorHex)
	local style = PaintConfig.finishes[paint.finish]
	local material = (Enum.Material :: any)[style.material]

	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part:HasTag(ModelContract.PAINTABLE_TAG) then
			part.Color = color
			part.Material = material
			part.Reflectance = style.reflectance
		end
	end
end

-- Records the confirmed paint on the model so every client can read it. Server only.
function VehicleAppearance.recordPaint(model: Model, paint: Types.Paint)
	model:SetAttribute(COLOR_ATTRIBUTE, paint.colorHex)
	model:SetAttribute(FINISH_ATTRIBUTE, paint.finish)
end

function VehicleAppearance.readPaint(model: Model): Types.Paint?
	local result = PaintRules.parse({
		colorHex = model:GetAttribute(COLOR_ATTRIBUTE),
		finish = model:GetAttribute(FINISH_ATTRIBUTE),
	})
	return if result.ok then result.value else nil
end

return VehicleAppearance
