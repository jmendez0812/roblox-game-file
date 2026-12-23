-- Mirror the authoritative lift sequence. Only preview welds are animated locally.
local Plan = require(game.ReplicatedStorage.Shared.Config.ServicePlan)
local Run = game:GetService("RunService")
local Camera = require("./CameraController")
local Controls = require("./CharacterControls")
local Installation = {}
local cleanup: (() -> ())? = nil

function Installation.stop()
	if cleanup then
		cleanup()
		cleanup = nil
	end
end

function Installation.play(car: Model, restore: { [BasePart]: number }, hud: any)
	if game.Players.LocalPlayer:GetAttribute("ReduceMotion") then
		return
	end
	local actor = game.Players.LocalPlayer.Character
	if not actor then
		return
	end
	local preview = car:FindFirstChild("Preview")
	local pieces: { [Weld]: { fit: CFrame, offset: Vector3, mount: string } } = {}
	if preview then
		for _, slot in preview:GetChildren() do
			for _, w in slot:GetDescendants() do
				if w:IsA("Weld") and w.Part0 == car.PrimaryPart then
					local side = if w.C0.X < 0 then -1 else 1
					local offset = if slot.Name == "Wheels" or slot.Name == "SideSkirts"
						then Vector3.new(side * 0.85, 0.15, 0)
						elseif slot.Name == "Hood" or slot.Name == "Spoiler" then Vector3.yAxis
							* 1.4
						else Vector3.new(
							0,
							0.18,
							if slot.Name == "FrontBumper" then -1.35 else 1.35
						)
					pieces[w] = { fit = w.C0, offset = offset, mount = slot.Name }
				end
			end
		end
	end
	local base = car:GetPivot()
	local scan = Instance.new("Part")
	scan.Name = "FitmentScan"
	scan.Anchored = true
	scan.CanCollide = false
	scan.CanTouch = false
	scan.CanQuery = false
	scan.CastShadow = false
	scan.Material = Enum.Material.Neon
	scan.Color = Color3.fromRGB(55, 217, 255)
	scan.Transparency = 0.84
	local _, size = car:GetBoundingBox()
	scan.Size = Vector3.new(size.X + 0.6, size.Y + 0.4, 0.075)
	scan.CFrame = base * CFrame.new(0, size.Y / 2, -size.Z / 2)
	scan.Parent = workspace
	local edge = Instance.new("SelectionBox")
	edge.Adornee = scan
	edge.Color3 = scan.Color
	edge.LineThickness = 0.035
	edge.Parent = scan
	Controls.setEnabled(false)
	Camera.setCoveredArea(0, 0.19)
	Camera.focus(car)
	local connection: RBXScriptConnection? = nil
	local last: number? = nil
	scan.Transparency = 1
	edge.Visible = false
	local function stop()
		if connection then
			connection:Disconnect()
		end
		scan:Destroy()
		for weld, piece in pieces do
			if weld.Parent then
				weld.C0 = piece.fit
			end
		end
		Camera.release()
		Camera.setCoveredArea(0, 0)
		Controls.setEnabled(true)
	end
	cleanup = stop
	connection = Run.RenderStepped:Connect(function()
		if not car.Parent then
			return
		end
		local stamp = tonumber(actor:GetAttribute("FittingAt"))
		local kind = tostring(actor:GetAttribute("WorkKind"))
		local mount = if kind == "Aero" then tostring(actor:GetAttribute("WorkMount")) else kind
		if stamp and last ~= stamp then
			last = stamp
			local target = actor:GetAttribute("WorkTarget")
			if typeof(target) == "Vector3" then
				local point = target:Lerp(actor:GetPivot().Position, 0.38)
				local rear = mount == "Exhaust" or mount == "RearBumper" or mount == "Spoiler"
				local yaw = if rear then -109 elseif mount == "Suspension" then -133 else -38
				Camera.workAt(point, yaw, if rear then 4 else 12)
			end
		elseif not stamp and last then
			last = nil
			Camera.workAt(nil, -52, 14)
		end
		edge.Visible = stamp ~= nil
		scan.Transparency = if stamp then 0.84 else 1
		if not stamp then
			hud.setMessage(
				"HYDRAULICS   /   "
					.. string.upper(tostring(car:GetAttribute("LiftState") or "Preparing"))
			)
			return
		end
		local t = math.clamp((workspace:GetServerTimeNow() - stamp) / Plan.duration, 0, 1)
		local fit = math.clamp((t - 0.15) / 0.61, 0, 1)
		local eased = fit * fit * (3 - 2 * fit)
		for weld, piece in pieces do
			if weld.Parent then
				weld.C0 = if piece.mount == mount
					then piece.fit + piece.offset * (1 - eased)
					else piece.fit
			end
		end
		base = car:GetPivot()
		local z = (t - 0.5) * size.Z * 1.16
		scan.CFrame = base * CFrame.new(0, size.Y / 2, z)
		for part, value in restore do
			if part.Parent then
				local start = if part:HasTag("Paintable") then 0.54 else 0.32
				local alpha =
					math.clamp((z - base:PointToObjectSpace(part.Position).Z) / 3 + 0.45, 0, 1)
				part.LocalTransparencyModifier = start + (value - start) * alpha
			end
		end
		hud.setMessage(string.format("%s    /    %02d%%", string.upper(mount), math.floor(t * 100)))
	end)
end
return Installation
