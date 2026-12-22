-- Render the replicated work pose on each client so it can follow the local rig.
local toolReach = require("./ToolReach")
local Audio = require("./UI/WorkshopAudio")
local Plan = require(game.ReplicatedStorage.Shared.Config.ServicePlan)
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

local function prop(character: Model, hand: BasePart, tablet: boolean, kind: string)
	local model = Instance.new("Model")
	model.Name = if tablet
		then "HeldTablet"
		elseif kind == "Paint" then "SprayGun"
		elseif kind == "Suspension" or kind == "Aero" then "Ratchet"
		else "SocketDriver"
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
		return p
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
	elseif kind == "Paint" then
		piece("Grip", v(0.24, 0.23, 0.72), at(0, 0, 0), ink)
		piece("Nozzle", v(0.88, 0.23, 0.23), at(0, -0.42, -0.28) * angle(0, 0, 90), chrome, true)
		piece("Cup", v(0.53, 0.43, 0.43), at(0, -0.27, -0.64) * angle(0, 90, 0), chrome, true)
		piece("Lid", v(0.07, 0.49, 0.49), at(0, -0.27, -0.91) * angle(0, 90, 0), ink, true)
		piece(
			"AirCap",
			v(0.14, 0.16, 0.16),
			at(0, -0.86, -0.28) * angle(0, 0, 90),
			Color3.fromHex("C59146"),
			true
		)
		local jet = piece("Air", v(0.1, 0.1, 0.1), at(0, -0.88, -0.28), chrome)
		jet.Transparency = 1
		local mist = Instance.new("ParticleEmitter")
		mist.Name = "Mist"
		mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
		mist.Color = ColorSequence.new((character:GetAttribute("SprayColor") or chrome) :: Color3)
		mist.Transparency = NumberSequence.new(0.75, 1)
		mist.Size = NumberSequence.new(0.14, 1.1)
		mist.EmissionDirection = Enum.NormalId.Bottom
		mist.SpreadAngle = Vector2.new(17, 17)
		mist.Rate = 48
		mist.Lifetime = NumberRange.new(0.18, 0.25)
		mist.Speed = NumberRange.new(5, 7)
		mist.Enabled = false
		mist.Parent = jet
	elseif kind == "Suspension" or kind == "Aero" then
		piece("Handle", v(0.24, 0.5, 0.24), at(0, 0, 0), ink)
		for i = -1, 1 do
			piece("Knurl", v(0.253, 0.048, 0.253), at(0, i * 0.15, 0), Color3.fromHex("485966"))
		end
		piece("Shaft", v(0.97, 0.125, 0.125), at(0, -0.64, 0) * angle(0, 0, 90), chrome, true)
		piece("Head", v(0.21, 0.34, 0.34), at(0, -1.13, 0) * angle(0, 90, 0), chrome, true)
		piece("Socket", v(0.26, 0.17, 0.17), at(0, -1.13, -0.21) * angle(0, 90, 0), ink, true)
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
		for i = 0, 2 do
			piece(
				"CoolingRing",
				v(0.043, 0.554, 0.554),
				at(0, 0.13 - i * 0.095, -0.39) * angle(0, 0, 90),
				ink,
				true
			)
		end
		piece("Gearbox", v(0.22, 0.48, 0.48), at(0, -0.59, -0.39) * angle(0, 0, 90), chrome, true)
		piece("Chuck", v(0.36, 0.36, 0.36), at(0, -0.74, -0.39) * angle(0, 0, 90), ink, true)
		local diode = piece("WorkLED", v(0.11, 0.045, 0.065), at(0, -0.17, -0.035), cyan)
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Bottom
		light.Angle = 54
		light.Range = 4
		light.Brightness = 1.25
		light.Enabled = false
		light.Parent = diode
		piece("Bit", v(0.44, 0.16, 0.16), at(0, -1.1, -0.39) * angle(0, 0, 90), chrome, true)
	end
	model.Parent = character
	return model
end

local function pose(character: Model, hand: BasePart, stamp: number?)
	local kind = tostring(character:GetAttribute("WorkKind"))
	local held = prop(character, hand, stamp == nil, kind)
	local led = held:FindFirstChildWhichIsA("SpotLight", true)
	local mist = held:FindFirstChildWhichIsA("ParticleEmitter", true)
	local body = held:FindFirstChildWhichIsA("BasePart")
	local audio = if stamp and body then Audio.tool(body, kind) else nil
	local reduced = Players.LocalPlayer:GetAttribute("ReduceMotion") == true
	local target = character:GetAttribute("WorkTarget")
	local torso = character:FindFirstChild("HumanoidRootPart")
	local joints: { [string]: any } = {}
	for _, joint in character:GetDescendants() do
		if joint:IsA("Motor6D") or joint:IsA("AnimationConstraint") then
			local key = string.gsub(joint.Name, " ", "")
			joints[key] = joint
		end
	end
	local function set(name: string, rotation: CFrame)
		local joint = joints[name]
		if joint and joint.Parent and (joint:IsA("Motor6D") or joint.Attachment0) then
			local basis = if joint:IsA("Motor6D")
				then joint.C0.Rotation
				else joint.Attachment0.CFrame.Rotation
			joint.Transform = basis:Inverse() * rotation * basis
		end
	end
	local solve = if stamp and typeof(target) == "Vector3"
		then toolReach(character, joints, kind, target)
		else nil
	held:SetAttribute("ArmIK", solve ~= nil)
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
		local t = math.clamp((workspace:GetServerTimeNow() - stamp) / Plan.duration, 0, 1)
		local reach = math.clamp(math.min(t * 4, (1 - t) * 5), 0, 1)
		reach = reach * reach * (3 - 2 * reach)
		local wheel = kind == "Wheels"
		local lower = kind == "Suspension"
		local overhead = kind == "Exhaust"
		local paint = kind == "Paint"
		local ratchet = lower or kind == "Aero"
		-- A shared server clock drives contact, sound and recoil on every client.
		local active = t >= 0.22 and t < 0.82
		local cycle = math.clamp((t - 0.22) / 0.6, 0, 1) * 3
		local stroke = math.min(2, math.floor(cycle))
		local phase = cycle - stroke
		local contact = active and (paint or ratchet or phase < 0.79)
		if audio then
			audio(contact, stroke, phase)
		end
		if mist then
			mist.Enabled = active and not reduced
		end
		if led then
			led.Enabled = active and not reduced
		end
		local moving = if reduced then 0 else reach
		-- Fast power stroke, slower reset. Soften both extremes.
		local travel = if phase < 0.38 then phase / 0.38 else (1 - phase) / 0.62
		local swing = (travel * travel * (3 - 2 * travel) * 2 - 1) * moving
		local recoil = if contact then math.sin(phase * math.pi * 14) * moving else 0
		local pass = -math.cos(cycle * math.pi) * moving
		local crouch = if wheel then 53 elseif lower then 43 else 0
		local bend = crouch * reach
		local drop = if torso and torso:IsA("BasePart")
			then torso.Size.Y * (1 - math.cos(math.rad(bend)))
			else 0
		if joints.Root then
			set("Root", at(0, -drop, 0))
			for _, side in { "Left", "Right" } do
				set(side .. "Hip", angle(bend, 0, 0))
				set(side .. "Knee", angle(-2 * bend, 0, 0))
				set(side .. "Ankle", angle(bend, 0, 0))
			end
		end
		local pitch = 0
		if typeof(target) == "Vector3" and torso and torso:IsA("BasePart") then
			local delta = target - torso.Position
			pitch = math.deg(
				math.atan2(
					delta.Y - 0.65 + drop,
					math.max(1, Vector3.new(delta.X, 0, delta.Z).Magnitude)
				)
			)
		end
		-- Account for the raised wrist and the driver barrel above the grip.
		local toolPitch = if wheel
			then -14
			elseif lower then -11
			elseif paint then -9
			elseif overhead then -5
			else -8
		local lean = if overhead then 11 elseif paint then -6 elseif lower then -22 else -13
		-- Step between lug positions, or overlap three horizontal spray passes.
		local index = math.min(2, stroke + math.clamp((phase - 0.78) / 0.22, 0, 1))
		local lug = index * math.pi * 2 / 3
		local sweep = if paint
			then 20 * pass
			elseif wheel then math.sin(lug) * 5 * moving
			elseif overhead then 3 * pass
			else 0
		local drive = if ratchet
			then (if lower then 10 else 7) * swing
			elseif paint then (1 - index) * 4 * moving
			elseif wheel then 4 * math.cos(lug) * moving + recoil
			else 1.6 * recoil
		local flex = if not joints.RightElbow then 0 elseif overhead then 40 else 21
		local brace = if paint then 0 elseif ratchet then 3 * swing else recoil
		set(
			"Waist",
			angle(
				lean * reach + brace * 0.36,
				sweep * 0.29,
				if lower then -5 * reach else -2 * reach
			)
		)
		if joints.RootJoint then
			-- R6 has no knees or waist. Settle into a staggered stance.
			set("RootJoint", at(0, -drop * 0.56, 0) * angle(lean * reach, 0, 0))
			set("RightHip", angle(bend * 0.65 - lean * reach, 0, 0))
			set("LeftHip", angle(-bend * 0.65 - lean * reach, 0, 0))
		end
		set("Neck", angle((pitch - lean) * reach + drive * 0.22, sweep * 0.36, 0))
		set(
			"RightShoulder",
			angle((90 + pitch + toolPitch - lean - flex) * reach + drive, 14 * reach + sweep, 0)
		)
		set("RightElbow", angle(flex * reach - drive * 0.55, 0, 0))
		set(
			"RightWrist",
			angle(
				-drive * 0.31,
				if paint then -sweep * 0.72 elseif ratchet then 14 * swing else 2.7 * recoil,
				if ratchet then 5 * swing else 0
			)
		)
		set(
			"LeftShoulder",
			angle(
				(if paint then 16 else 64 + pitch - lean) * reach + brace,
				-16 * reach + sweep * 0.34,
				0
			)
		)
		set(
			"LeftElbow",
			angle((if overhead then 33 elseif paint then 27 else 21) * reach - brace, 0, 0)
		)
		if solve then
			solve(reach, lug, pass, swing, recoil, moving)
		end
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
