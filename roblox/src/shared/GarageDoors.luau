--!strict
--[[
	GarageDoors — open / close the Stage 2 roll-up door curtains.

	Works on the Part blockout (each curtain is a Model named DOR_<...>_Curtain)
	and on the imported .glb (each curtain is a MeshPart with the same name).
	Heights come from GarageLayout.doors (curtain bottom above the floor).

		local Doors = require(game.ReplicatedStorage.Garage.GarageDoors)
		Doors.set(garageModel, "DOR_Lobby_N_TrackExit_02_Curtain", "closed")  -- "open" | "closed" | "rest" | number
		Doors.setAll(garageModel, "open")

	Moves the curtain straight up/down (it slides into the coil housing when
	open). Pass `tweenTime` to animate with TweenService.
]]

local TweenService = game:GetService("TweenService")
local Layout = require(script.Parent.GarageLayout)

local GarageDoors = {}

local function info(name: string)
	for _, d in (Layout :: any).doors or {} do
		if d.name == name then
			return d
		end
	end
	return nil
end

function GarageDoors.set(garage: Instance, name: string, target: string | number, tweenTime: number?)
	local d = info(name)
	assert(d, "Unknown door: " .. name)
	local inst = garage:FindFirstChild(name, true)
	assert(inst and (inst:IsA("Model") or inst:IsA("BasePart")), "Door object not found: " .. name)
	local goal: number = if typeof(target) == "number" then target else (d :: any)[target :: string]
	assert(typeof(goal) == "number", "target must be open/closed/rest or a number")
	local current: number = inst:GetAttribute("DoorBottom") or d.rest
	local delta = goal - current
	inst:SetAttribute("DoorBottom", goal)
	local up = if garage:IsA("Model") then (garage :: Model):GetPivot().UpVector else Vector3.yAxis
	local from = (inst :: any):GetPivot() :: CFrame
	local to = from + up * delta
	if tweenTime and tweenTime > 0 then
		local v = Instance.new("CFrameValue")
		v.Value = from
		v.Changed:Connect(function(cf)
			(inst :: any):PivotTo(cf)
		end)
		local tw = TweenService:Create(v, TweenInfo.new(tweenTime, Enum.EasingStyle.Sine), { Value = to })
		tw.Completed:Once(function()
			v:Destroy()
		end)
		tw:Play()
	else
		(inst :: any):PivotTo(to)
	end
end

function GarageDoors.setAll(garage: Instance, target: string | number, tweenTime: number?)
	for _, d in (Layout :: any).doors or {} do
		if garage:FindFirstChild(d.name, true) then
			GarageDoors.set(garage, d.name, target, tweenTime)
		end
	end
end

return GarageDoors
