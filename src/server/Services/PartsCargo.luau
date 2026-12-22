-- Cosmetic cargo is replicated so other builders can see each pickup. It grants no inventory.
local RS = game:GetService("ReplicatedStorage")
local Workshop = require(RS.Shared.Config.Workshop)
local Types = require(RS.Shared.Types)
local Cargo = {}

function Cargo.clear(player: Player)
	local character = player.Character
	if character then
		character:SetAttribute("FittingAt", nil)
	end
	local stack = character and character:FindFirstChild("WorkshopCargo")
	if stack then
		stack:Destroy()
	end
end

local function addCase(root: BasePart, stack: Instance, id: string)
	if stack:FindFirstChild(id) then
		return
	end
	local station = Workshop.stations[id]
	local stripe = Color3.fromHex(station.color)
	local black = Color3.fromRGB(22, 29, 38)
	local metal = Color3.fromRGB(143, 155, 168)
	local height = -0.92 + #stack:GetChildren() * 0.58
	local case = Instance.new("Model")
	case.Name = id
	local function piece(name: string, offset: Vector3, size: Vector3, color: Color3): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.Massless = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.CFrame = root.CFrame * CFrame.new(0, height, root.Size.Z / 2 + 0.57) * CFrame.new(offset)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = p
		weld.Parent = p
		p.Parent = case
		return p
	end
	local body = piece("Case", Vector3.zero, Vector3.new(2.24, 0.47, 1.06), black)
	piece("Lid", Vector3.new(0, 0.23, 0), Vector3.new(2.3, 0.1, 1.1), stripe)
	for _, side in { -1, 1 } do
		piece("Clasp", Vector3.new(side * 0.89, 0.07, 0.55), Vector3.new(0.13, 0.26, 0.07), metal)
	end
	local face = Instance.new("SurfaceGui")
	face.Face = Enum.NormalId.Back
	face.CanvasSize = Vector2.new(448, 94)
	face.LightInfluence = 0
	face.Parent = body
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromScale(0.15, 0.2)
	label.Size = UDim2.fromScale(0.7, 0.62)
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.fromRGB(233, 243, 255)
	label.Text = string.upper(station.label)
	label.Parent = face
	case.Parent = stack
end

function Cargo.request(
	player: Player,
	department: unknown,
	car: Model?
): Types.RemoteResult<boolean>
	if department == "Tablet" or department == "Stow" then
		local avatar = player.Character
		if
			not avatar
			or (
				department == "Tablet"
				and (player:GetAttribute("MatchId") or avatar:GetAttribute("FittingAt"))
			)
		then
			return { ok = false, error = "Unavailable" }
		end
		avatar:SetAttribute("HoldingTablet", if department == "Tablet" then true else nil)
		return { ok = true, value = true }
	end
	if department == "Clear" then
		Cargo.clear(player)
		return { ok = true, value = true }
	end
	if
		not car
		or player:GetAttribute("MatchId")
		or type(department) ~= "string"
		or (department ~= "Fit" and not Workshop.stations[department])
	then
		return { ok = false, error = "Unavailable" }
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if
		not character
		or not humanoid
		or humanoid.Health <= 0
		or not root
		or not root:IsA("BasePart")
	then
		return { ok = false, error = "NoCharacter" }
	end
	if department == "Fit" then
		local cases = character:FindFirstChild("WorkshopCargo")
		local pivot = car:GetPivot()
		if
			not cases
			or not car:GetAttribute("IsInBay")
			or humanoid.SeatPart
			or character:GetAttribute("FittingAt")
			or (root.Position - (pivot.Position + Vector3.yAxis * 3)).Magnitude > 14
		then
			return { ok = false, error = "OutOfRange" }
		end
		-- Orient the player at the work surface using the server's parked model.
		local rear = cases:FindFirstChild("Exhaust") ~= nil
		local size = car:GetExtentsSize()
		local z = if rear then size.Z * 0.5 + 2.98 else -size.Z * 0.31
		local x = if rear then -1.25 else size.X * 0.5 + 2.93
		local height = humanoid.HipHeight + root.Size.Y / 2
		if humanoid.RigType == Enum.HumanoidRigType.R6 then
			height += 2
		end
		local station = pivot * CFrame.new(x, height + 0.12, z)
		local facing = if rear then Vector3.new(0.25, 0, -1) else Vector3.new(-1, 0, 0)
		character:PivotTo(station * CFrame.lookAt(Vector3.zero, facing))
		root.AssemblyLinearVelocity = Vector3.zero
		character:SetAttribute("HoldingTablet", nil)
		local stamp = workspace:GetServerTimeNow()
		character:SetAttribute("FittingAt", stamp)
		task.delay(3, function()
			if character:GetAttribute("FittingAt") == stamp then
				character:SetAttribute("FittingAt", nil)
			end
		end)
		return { ok = true, value = true }
	end
	local counter = workspace.Garage.PartsCounters:FindFirstChild(department)
	local cabinet = counter and counter:FindFirstChild("Cabinet")
	if
		not cabinet
		or not cabinet:IsA("BasePart")
		or (root.Position - cabinet.Position).Magnitude > 12
	then
		return { ok = false, error = "OutOfRange" }
	end
	local stack: Instance = character:FindFirstChild("WorkshopCargo") or Instance.new("Folder")
	stack.Name = "WorkshopCargo"
	stack.Parent = character
	addCase(root, stack, department)
	return { ok = true, value = true }
end
return Cargo
