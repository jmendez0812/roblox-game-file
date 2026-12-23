-- Solve the two arm links after locomotion and torso animation have been applied.
local function frames(joint: any): (CFrame, CFrame)
	if joint:IsA("Motor6D") then
		return joint.C0, joint.C1
	end
	return joint.Attachment0.CFrame, joint.Attachment1.CFrame
end

local function orient(link: Vector3, direction: Vector3): CFrame
	return CFrame.fromRotationBetweenVectors(link.Unit, direction.Unit)
end

type Solver = (number, number, number, number, number, number) -> ()
return function(character: Model, joints: { [string]: any }, kind: string, point: Vector3): Solver?
	local chest = character:FindFirstChild("UpperTorso")
	local root = character:FindFirstChild("HumanoidRootPart")
	local shoulder, elbow, wrist = joints.RightShoulder, joints.RightElbow, joints.RightWrist
	if
		not (
			chest
			and chest:IsA("BasePart")
			and root
			and root:IsA("BasePart")
			and shoulder
			and elbow
			and wrist
		)
	then
		return nil
	end
	for _, joint in { shoulder, elbow, wrist } do
		if not joint:IsA("Motor6D") and not (joint.Attachment0 and joint.Attachment1) then
			return nil
		end
	end
	local s0, s1 = frames(shoulder)
	local e0, e1 = frames(elbow)
	local w0, w1 = frames(wrist)
	local upper = e0.Position - s1.Position
	local lower = w0.Position - e1.Position
	local a, b = upper.Magnitude, lower.Magnitude
	if math.min(a, b) < 0.05 then
		return nil
	end
	local spray = kind == "Paint"
	local socket = kind == "Suspension" or kind == "Aero"
	-- Offsets from the R15 hand origin to the working ends of the welded tools.
	local tip = if spray
		then Vector3.new(0, -1.10, -0.28)
		elseif socket then Vector3.new(0, -1.35, -0.34)
		else Vector3.new(0, -1.54, -0.39)
	return function(
		weight: number,
		lug: number,
		pass: number,
		swing: number,
		recoil: number,
		moving: number
	)
		local basis = root.CFrame.Rotation
		local start = chest.CFrame * s0
		local target = point
		if kind == "Wheels" then
			target += basis * Vector3.new(
				0.22 * math.sin(lug) * moving,
				0.22 * math.cos(lug) * moving,
				0.08
			)
		elseif spray then
			target += basis * Vector3.new(0.83 * pass, 0.16 * swing, 0.77)
		end
		local aim = basis:VectorToObjectSpace(target - start.Position)
		local tilt = math.atan2(aim.Y - (if socket then 0 else 0.32), math.max(0.3, -aim.Z))
		local hand = basis * CFrame.Angles(tilt, 0, 0) * CFrame.Angles(math.pi / 2, 0, 0)
		if socket then
			hand *= CFrame.Angles(0, 0, math.rad(13) * swing)
		elseif not spray then
			target -= hand.UpVector * (0.013 * recoil)
		end
		local delta = target + hand * (w1.Position - tip) - start.Position
		if delta.Magnitude < 0.001 then
			return
		end
		local axis = delta.Unit
		local distance = math.clamp(delta.Magnitude, math.abs(a - b) + 0.01, a + b - 0.005)
		local pole = basis * Vector3.new(0.62, -1, 0.35)
		local side = pole - axis * pole:Dot(axis)
		if side.Magnitude < 0.001 then
			return
		end
		local along = (a * a - b * b + distance * distance) / (2 * distance)
		local elbowDelta = axis * along + side.Unit * math.sqrt(math.max(0, a * a - along * along))
		local upperRot = basis * orient(upper, basis:VectorToObjectSpace(elbowDelta))
		local lowerRot = basis
			* orient(lower, basis:VectorToObjectSpace(axis * distance - elbowDelta))
		local function blend(j: any, parent: CFrame, child: CFrame)
			local desired = parent.Rotation:Inverse() * child.Rotation
			j.Transform = j.Transform:Lerp(desired, weight)
		end
		blend(shoulder, start, upperRot * s1)
		blend(elbow, upperRot * e0, lowerRot * e1)
		blend(wrist, lowerRot * w0, hand * w1)
	end
end
