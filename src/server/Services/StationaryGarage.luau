-- Keep exterior shutters closed while the track is in server storage.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StationaryGarage = {}

function StationaryGarage.isExterior(name: string): boolean
	return string.find(name, "_TrackExit_", 1, true) ~= nil
		or string.find(name, "_Outer_", 1, true) ~= nil
end

function StationaryGarage.start()
	local garage = workspace.Garage
	local doors = (require)(ReplicatedStorage.Garage.GarageDoors)
	local layout = (require)(ReplicatedStorage.Garage.GarageLayout)
	for _, door in layout.doors do
		if StationaryGarage.isExterior(door.name) and garage:FindFirstChild(door.name, true) then
			doors.set(garage, door.name, "closed")
		end
	end
	for _, item in garage:GetDescendants() do
		if item:IsA("TextLabel") then
			item.Text = item.Text:gsub("TRACK EXITS", "WORKSHOP"):gsub("TRACK EXIT", "SERVICE BAY")
		end
	end
end

return StationaryGarage
