-- Budget for a comparison pair even when all twelve bays are occupied.
local Tags = game:GetService("CollectionService")
local Detail = require("./Controllers/VehicleDetail")
local coat = require("./Controllers/PearlFinish")
local function release(set: any)
	set.coat.destroy()
	set.folder:Destroy()
end
local active: { [Model]: any } = {}
local elapsed = 1
local function selectCars(camera: Camera)
	local distances: { [Model]: number } = {}
	local candidates: { Model } = {}
	for _, car in Tags:GetTagged("ShowdownVehicle") do
		if not car:IsA("Model") or not car.PrimaryPart or not car:IsDescendantOf(workspace) then
			continue
		end
		local point = car.PrimaryPart.Position
		local distance = (camera.CFrame.Position - point).Magnitude
		if distance > 50 or (point - camera.CFrame.Position):Dot(camera.CFrame.LookVector) < -8 then
			continue
		end
		distances[car] = distance
		table.insert(candidates, car)
	end
	table.sort(candidates, function(a, b)
		return distances[a] < distances[b]
	end)
	for car, set in active do
		if
			(car ~= candidates[1] and car ~= candidates[2])
			or set.wheels ~= Detail.wheels(car)
			or not set.paint.Parent
		then
			release(set)
			active[car] = nil
		end
	end
	for i = 1, math.min(2, #candidates) do
		local car = candidates[i]
		local wheels = Detail.wheels(car)
		if wheels and not active[car] then
			local details = Detail.create(car, wheels)
			if details then
				active[car] = {
					folder = details.folder,
					paint = details.paint,
					wheels = wheels,
					update = details.update,
					coat = coat(car),
				}
			end
		end
	end
end

game:GetService("RunService").PreRender:Connect(function(dt)
	elapsed += dt
	local camera = workspace.CurrentCamera
	if camera and elapsed >= 0.18 then
		elapsed = 0
		selectCars(camera)
	end
	for car, set in active do
		if not car.Parent or not set.wheels.Parent then
			release(set)
			active[car] = nil
			elapsed = 1
		else
			set.update()
			set.coat.update(camera)
		end
	end
end)
