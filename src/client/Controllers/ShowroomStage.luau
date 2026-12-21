-- Keep people out of the shot without affecting anyone exploring the showroom.
local Players = game:GetService("Players")
local Stage = {}

function Stage.clearSightline(): () -> ()
	local connections: { RBXScriptConnection } = {}
	local hidden: { [BasePart]: number } = {}
	local function hide(part: Instance)
		if part:IsA("BasePart") and hidden[part] == nil then
			hidden[part] = part.LocalTransparencyModifier
			part.LocalTransparencyModifier = 1
		end
	end
	local function character(model: Model)
		table.insert(connections, model.DescendantAdded:Connect(hide))
		for _, child in model:GetDescendants() do
			hide(child)
		end
	end
	local function watch(player: Player)
		table.insert(connections, player.CharacterAdded:Connect(character))
		if player.Character then
			character(player.Character)
		end
	end
	table.insert(connections, Players.PlayerAdded:Connect(watch))
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
		for part, value in hidden do
			part.LocalTransparencyModifier = value
		end
	end
end

-- Soft contact under the chassis even when dynamic shadows are off.
function Stage.ground(car: Model)
	local bounds, size = car:GetBoundingBox()
	local pivot = car:GetPivot()
	local center = pivot:PointToObjectSpace(bounds.Position)
	for layer = 1, 5 do
		local shade = Instance.new("Part")
		shade.Name = "ContactShadow"
		shade.Anchored = true
		shade.CanCollide = false
		shade.CanQuery = false
		shade.CanTouch = false
		shade.CastShadow = false
		shade.Color = Color3.new(0, 0, 0)
		shade.Transparency = 0.76 + layer * 0.039
		shade.Size = Vector3.new(1, 0.02, 1)
		shade.CFrame = pivot * CFrame.new(center.X, 0.009 + layer * 0.002, center.Z)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Scale = Vector3.new(size.X * (0.8 + layer * 0.12), 0.5, size.Z * (0.8 + layer * 0.056))
		mesh.Parent = shade
		shade.Parent = car
	end
end
return Stage
