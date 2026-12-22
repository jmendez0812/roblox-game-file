-- Render the replicated work pose on each client so it can follow the local rig.
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local cyan = Color3.fromHex("54DDE9")
local ink = Color3.fromHex("152334")
local chrome = Color3.fromHex("B1BCC6")
local v = Vector3.new
local at = CFrame.new
local function angle(x: number, y: number, z: number)
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

local function prop(character: Model, hand: BasePart, tablet: boolean)
	local model = Instance.new("Model")
	model.Name = if tablet then "HeldTablet" else "SocketDriver"
	local grip = at(0, if hand.Name == "Right Arm" then -0.92 else -0.22, 0)
	local function piece(
		name: string,
		size: Vector3,
		offset: CFrame,
		color: Color3,
		round: boolean?
	)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = if color == cyan
			then Enum.Material.Neon
			elseif color == chrome then Enum.Material.Metal
			else Enum.Material.SmoothPlastic
		if round then
			p.Shape = Enum.PartType.Cylinder
		end
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		p.CastShadow = false
		p.CFrame = hand.CFrame * grip * offset
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = hand
		weld.Part1 = p
		weld.Parent = p
		p.Parent = model
	end
	if tablet then
		grip *= at(-0.84, -0.18, 0) * angle(-121, 0, 0)
		piece("Bezel", v(2.23, 1.46, 0.135), CFrame.identity, ink)
		piece("Glass", v(2.02, 1.25, 0.025), at(0, 0, 0.074), Color3.fromHex("23506A"))
		piece("Rail", v(1.7, 0.075, 0.024), at(0, 0.46, 0.093), cyan)
		for i = 0, 2 do
			piece("Check", v(0.12, 0.12, 0.026), at(0.76, 0.18 - i * 0.27, 0.093), cyan)
			piece(
				"Entry",
				v(1.14 - i * 0.15, 0.06, 0.026),
				at(-0.14, 0.18 - i * 0.27, 0.093),
				chrome
			)
		end
		piece("Backplate", v(1.98, 1.24, 0.03), at(0, 0, -0.076), Color3.fromHex("344154"))
		for i = -1, 1 do
			piece("Badge", v(0.12, 0.42, 0.035), at(i * 0.22, 0, -0.098) * angle(0, 0, -28), cyan)
		end
	else
		piece("Handle", v(0.26, 0.3, 0.81), at(0, 0, 0.05), ink)
		piece("Battery", v(0.54, 0.52, 0.3), at(0, 0, 0.53), ink)
		piece("Stripe", v(0.55, 0.53, 0.065), at(0, 0, 0.48), cyan)
		piece(
			"Motor",
			v(0.85, 0.54, 0.54),
			at(0, -0.2, -0.39) * angle(0, 0, 90),
			Color3.fromHex("EC692B"),
			true
		)
		piece("Chuck", v(0.36, 0.36, 0.36), at(0, -0.74, -0.39) * angle(0, 0, 90), ink, true)
		piece("Bit", v(0.44, 0.16, 0.16), at(0, -1.1, -0.39) * angle(0, 0, 90), chrome, true)
	end
	model.Parent = character
	return model
end

local function pose(character: Model, hand: BasePart, stamp: number?)
	local held = prop(character, hand, stamp == nil)
	local joints: { [string]: any } = {}
	for _, joint in character:GetDescendants() do
		if joint:IsA("Motor6D") or joint:IsA("AnimationConstraint") then
			local key = string.gsub(joint.Name, " ", "")
			joints[key] = joint
		end
	end
	local function set(name: string, rotation: CFrame)
		local joint = joints[name]
		if joint and joint.Parent then
			local basis = if joint:IsA("Motor6D")
				then joint.C0.Rotation
				else joint.Attachment0.CFrame.Rotation
			joint.Transform = basis:Inverse() * rotation * basis
		end
	end
	local animator = character:FindFirstChildWhichIsA("Animator", true)
	local update = Run.PreSimulation:Connect(function()
		if animator and animator.EvaluationThrottled then
			return
		end
		if not stamp then
			set("RightShoulder", angle(52, 8, 0))
			set("RightElbow", angle(29, 0, 0))
			set("LeftShoulder", angle(52, -8, 0))
			set("LeftElbow", angle(28, 0, 0))
			set("Neck", angle(-16, 0, 0))
			return
		end
		local t = math.clamp((workspace:GetServerTimeNow() - stamp) / 2.1, 0, 1)
		local reach = math.clamp(math.min(t * 4, (1 - t) * 5), 0, 1)
		reach = reach * reach * (3 - 2 * reach)
		local stroke = math.sin(t * math.pi * 8) * reach
		set("Waist", angle(-24 * reach, 6 * reach, 0))
		set("Neck", angle(-14 * reach, 0, 0))
		set("RightShoulder", angle(20 + 34 * reach + stroke * 5, 9 * reach, 0))
		set("RightElbow", angle(22 + 8 * stroke, 0, 0))
		set("RightWrist", angle(0, stroke * 18, 0))
		set("LeftShoulder", angle(50 * reach, -14 * reach, 0))
		set("LeftElbow", angle(20 * reach, 0, 0))
	end)
	return function()
		update:Disconnect()
		held:Destroy()
	end
end

local function watch(character: Model)
	local stop: (() -> ())? = nil
	local function refresh()
		if stop then
			stop()
			stop = nil
		end
		local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
		local stamp = tonumber(character:GetAttribute("FittingAt"))
		if hand and hand:IsA("BasePart") and (stamp or character:GetAttribute("HoldingTablet")) then
			stop = pose(character, hand, stamp)
		end
	end
	character:GetAttributeChangedSignal("HoldingTablet"):Connect(refresh)
	character:GetAttributeChangedSignal("FittingAt"):Connect(refresh)
	character.ChildAdded:Connect(function(child)
		if child.Name == "RightHand" or child.Name == "Right Arm" then
			refresh()
		end
	end)
	character.AncestryChanged:Connect(function()
		if not character:IsDescendantOf(workspace) and stop then
			stop()
			stop = nil
		end
	end)
	refresh()
end
local function observe(player: Player)
	player.CharacterAdded:Connect(watch)
	if player.Character then
		watch(player.Character)
	end
end
Players.PlayerAdded:Connect(observe)
for _, player in Players:GetPlayers() do
	observe(player)
end
