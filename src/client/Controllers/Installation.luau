-- Animate only the local preview. The server receives one build at the end.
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
	local base = car:GetPivot()
	local preview = car:FindFirstChild("Preview")
	local pieces: { [Weld]: { fit: CFrame, offset: Vector3 } } = {}
	local rear = false
	if preview then
		for _, slot in preview:GetChildren() do
			local back = slot.Name == "Exhaust"
				or slot.Name == "RearBumper"
				or slot.Name == "Spoiler"
			rear = rear or back
			for _, w in slot:GetDescendants() do
				if w:IsA("Weld") and w.Part0 == car.PrimaryPart then
					local side = if w.C0.X < 0 then -1 else 1
					local offset = if slot.Name == "Wheels" or slot.Name == "SideSkirts"
						then Vector3.new(side * 2, 0.45, 0)
						elseif slot.Name == "Hood" or slot.Name == "Spoiler" then Vector3.new(
							0,
							2,
							0
						)
						else Vector3.new(0, 0.65, if back then 2.6 else -2.6)
					pieces[w] = { fit = w.C0, offset = offset }
				end
			end
		end
	end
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
	Camera.lookFrom(if rear then -135 else -52)
	local function stop()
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
	local elapsed = 0
	while elapsed < 2.1 and cleanup == stop and car.Parent do
		local t = elapsed / 2.1
		local fit = math.clamp((t - 0.27) / 0.57, 0, 1)
		local eased = fit * fit * (3 - 2 * fit)
		for weld, piece in pieces do
			if weld.Parent then
				weld.C0 = piece.fit + piece.offset * (1 - eased)
			end
		end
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
		hud.setMessage(string.format("FITTING PARTS    %02d%%", math.floor(t * 100)))
		elapsed += Run.RenderStepped:Wait()
	end
	if cleanup == stop then
		Installation.stop()
	end
end
return Installation
