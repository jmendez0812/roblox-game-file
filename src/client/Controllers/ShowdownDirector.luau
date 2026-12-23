local RS = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local Stage = require("./ShowdownStage")
local Audio = require("../UI/ShowdownAudio")
local Cars = require(RS.Shared.Config.VehicleConfig)
local Parts = require(RS.Shared.Config.PartConfig)
local v = Vector3.new
local Director = {}
local function smooth(t: number)
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Derive the shot list from the frozen model, including optional slots with no factory part.
local function details(car: Model, id: string)
	local definition = Cars[id]
	local root = car.PrimaryPart
	local fitted = car:FindFirstChild("Fitted")
	local shots = {}
	local function add(title: string, anchor: string, offset: Vector3)
		local mount = root and root:FindFirstChild(anchor)
		if mount and mount:IsA("Attachment") then
			table.insert(shots, { title = title, point = mount.WorldPosition, offset = offset })
		end
	end
	for _, slot in definition.slots do
		local item = fitted and fitted:FindFirstChild(slot)
		local partId = item and item:GetAttribute("PartId")
		if type(partId) == "string" and Parts[partId] and partId ~= definition.stockParts[slot] then
			local rear = slot == "Exhaust" or slot == "RearBumper" or slot == "Spoiler"
			local side = slot == "SideSkirts" or slot == "Wheels"
			local offset = if rear
				then v(4, if slot == "Spoiler" then 2 else 0.65, 8)
				elseif side then v(8, 1, -3)
				else v(4, 4, -9)
			add(
				Parts[partId].displayName,
				if slot == "Wheels" then "FrontRightWheel" else slot,
				offset
			)
		end
	end
	local stance = car:GetAttribute("Suspension")
	if stance and stance ~= definition.defaultSuspension then
		add(tostring(stance) .. " suspension", "RearRightWheel", v(8, 0.3, 3))
	end
	local paint = tostring(car:GetAttribute("PaintFinish"))
		.. "   /   "
		.. tostring(car:GetAttribute("PaintColor"))
	table.insert(shots, {
		title = paint,
		point = car:GetPivot():PointToWorldSpace(v(0, 2, -3)),
		offset = v(9, 4, -11),
	})
	return shots
end

function Director.new()
	local camera = assert(workspace.CurrentCamera, "Missing competition camera")
	local oldType, oldFrame, oldFocus, oldFov =
		camera.CameraType, camera.CFrame, camera.Focus, camera.FieldOfView
	local set = Stage.new()
	local audio = Audio(set)
	local models: { [number]: any } = {}
	local state: any = nil
	local hud: any = nil
	local skipped = false
	local reduced = false
	local stopped = false
	local previous = ""
	local blendStart = 0
	local from = camera.CFrame
	local fromFov = camera.FieldOfView
	local detour = Vector3.zero
	local connection: RBXScriptConnection?
	local function clear(i: number)
		if models[i] then
			models[i].car:Destroy()
			models[i] = nil
		end
	end
	local function stop()
		if stopped then
			return
		end
		stopped = true
		if connection then
			connection:Disconnect()
		end
		clear(1)
		clear(2)
		set.model:Destroy()
		camera.CFrame = oldFrame
		camera.Focus = oldFocus
		camera.FieldOfView = oldFov
		camera.CameraType = oldType
	end
	local function mount(folder: Instance, i: number, slot: number?)
		if not slot then
			clear(i)
			return true
		end
		local current = models[i]
		if current and current.slot == slot then
			return true
		end
		local source = folder:FindFirstChild(tostring(slot))
		if not source or not source:IsA("Model") or not source.PrimaryPart then
			return false
		end
		clear(i)
		local car = Stage.mount(source, set.stations[i], i == 1)
		local shots = details(car, state.roster[slot].vehicle)
		local titles = {}
		for _, detail in shots do
			table.insert(titles, detail.title)
		end
		models[i] =
			{ slot = slot, car = car, shots = shots, summary = table.concat(titles, "    /    ") }
		return true
	end
	local function frame(dt: number)
		if stopped or not state or not hud.root.Parent then
			return
		end
		if workspace.CurrentCamera ~= camera then
			stop()
			return
		end
		local folder = RS:FindFirstChild(state.id)
		local phase = state.phase
		local intro = phase == "Intro"
		local results = phase == "Results"
		local vote = phase == "Vote"
		if intro and folder then
			folder = folder:FindFirstChild("Grid")
		end
		if not folder then
			return
		end
		local now = workspace:GetServerTimeNow()
		local elapsed = math.max(0, now - state.started)
		local duration = state.deadline - state.started
		local motion = not (reduced or skipped)
		local side = 0
		local cue = "Open"
		local age = elapsed
		local left = state.show or 1
		local right: number? = nil
		local winner = false
		local decision = false
		local shot: any = nil
		if intro then
			local span = (duration - 3.2) / state.count
			local index = math.clamp(math.floor((elapsed - 1.45) / span) + 1, 1, state.count)
			if skipped then
				index = 1
			end
			left = math.floor((index - 1) / 2) * 2 + 1
			if left < state.count then
				right = left + 1
			end
			if elapsed >= duration - 1.75 or skipped then
				cue = "Grid"
				age = elapsed - (duration - 1.75)
			elseif elapsed >= 1.45 then
				side = if left == index then 1 else 2
				cue = "Reveal" .. index
				age = elapsed - 1.45 - span * (index - 1)
			end
		elseif results then
			left = state.rows[1].slot
			right = state.rows[2] and state.rows[2].slot
			decision = elapsed >= 2.4 or skipped
			winner = decision and not state.message and (not right or state.rows[2].rank ~= 1)
			side = if winner then 1 else 0
			cue = if decision then "Verdict" else "Scores"
			age = if skipped then 1 elseif decision then elapsed - 2.4 else elapsed
		else
			side = 1
			cue = phase .. left
		end
		if not mount(folder, 1, left) or not mount(folder, 2, right) then
			return
		end
		if not right and side == 0 then
			side = 1
		end
		local active = models[math.max(side, 1)]
		if not intro and not results and not skipped then
			local index = if vote
				then math.floor(elapsed / 3.6) + 3
				else math.floor((elapsed - 1.6) / 1.7) + 1
			if index >= 1 and index <= #active.shots and (not vote or elapsed < 12) then
				shot = active.shots[index]
				age = if vote then elapsed % 3.6 else (elapsed - 1.6) % 1.7
				cue = "Detail" .. left .. "/" .. index
			end
		end
		local key = phase .. cue .. (if skipped then "Hold" else "")
		local switched = key ~= previous
		if switched then
			from = camera.CFrame
			fromFov = camera.FieldOfView
			blendStart = if previous == "" then now - 1 else now
			previous = key
			hud.update(
				side,
				left,
				right,
				if shot then shot.title elseif not intro then active.summary else nil,
				decision
			)
			set.model:SetAttribute("Shot", cue)
			set.model:SetAttribute("Slot", active.slot)
			set.model:SetAttribute("Skipped", skipped)
		end
		local aspect =
			math.clamp(camera.ViewportSize.X / math.max(1, camera.ViewportSize.Y), 0.32, 4)
		local eye: Vector3
		local focus: Vector3
		local drift = if motion then math.sin(age * 0.66) else 0
		local fov = 39
		if side == 0 then
			focus = set.origin.Position + v(0, 3, 0)
			eye = set.origin.Position
				+ v(
					drift * 4,
					if cue == "Open" then 12 - drift * 4 else 6,
					-math.clamp(55 / aspect, 32, 45)
				)
			fov = math.max(48, math.deg(2 * math.atan(0.56 / aspect)))
		else
			local axis = set.stations[side].pivot
			if shot then
				focus = shot.point
				eye = focus
					+ axis:VectorToWorldSpace(CFrame.Angles(0, drift * 0.19, 0) * shot.offset)
				fov = 44
			else
				local arc = if motion
					then (if winner
						then -0.55 + 0.97 * smooth(age / 8)
						else math.sin(age * (if vote then 0.25 else 0.64)))
					else 0
				local angle = (if side == 1 then 0.72 else -0.72)
					+ (if winner then 0.43 else 0.26) * arc
				focus = axis.Position + v(0, 2.1, 0)
				eye = axis:PointToWorldSpace(
					v(
						math.sin(angle) * 23,
						if winner then 2.6 + drift else 4 + drift * 2,
						-math.cos(angle) * 23
					)
				)
			end
			if aspect < 1.35 then
				local scale = 1.35 / aspect
				eye = focus + (eye - focus) * math.min(1.55, scale)
				fov =
					math.deg(2 * math.atan(math.tan(math.rad(fov / 2)) * math.max(1, scale / 1.55)))
			end
			if hud.split then
				fov = math.min(113, fov + 12)
				local direction = (focus - eye).Unit
				local shift = direction:Cross(Vector3.yAxis).Unit
					* (focus - eye).Magnitude
					* 0.42
					* math.tan(math.rad(fov / 2))
					* math.min(aspect, 1.8)
				eye += shift
				focus += shift
			end
		end
		-- Arc around the outside fender when changing ends of the car.
		if switched then
			detour = Vector3.zero
			local axis = set.stations[1].pivot
			local a = axis:PointToObjectSpace(from.Position)
			local b = axis:PointToObjectSpace(eye)
			if side == 1 and a.Z * b.Z < 0 and math.abs(a.Z - b.Z) > 14 then
				detour = axis.RightVector * math.max(0, 14 - (a.X + b.X) / 2)
			end
		end
		local alpha = if motion then smooth((now - blendStart) / 0.58) else 1
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = from:Lerp(CFrame.lookAt(eye, focus), alpha)
			+ detour * (4 * alpha * (1 - alpha))
		camera.FieldOfView = fromFov + (fov - fromFov) * alpha
		camera.Focus = CFrame.new(focus)
		for i, station in set.stations do
			local level = if not models[i] then 0.06 elseif side == 0 or side == i then 1 else 0.27
			station.light(
				level,
				if results
						and decision
						and not state.message
						and (not winner or i == 1)
					then smooth(age / 0.6)
					else 0,
				dt,
				reduced
			)
		end
		audio(
			if skipped then "Still" else cue,
			math.max(age, 0),
			side,
			decision and not state.message and not skipped
		)
		hud.progress(math.clamp(elapsed / duration, 0, 1))
	end
	connection = Run.RenderStepped:Connect(function(dt)
		local ok, err = pcall(function()
			frame(dt)
			return true
		end)
		if not ok then
			stop()
			warn("[ShowdownDirector]", err)
		end
	end)
	return {
		stop = stop,
		play = function(snapshot: any, view: any, reduce: boolean)
			if not state or state.started ~= snapshot.started then
				skipped = false
			end
			state = snapshot
			hud = view
			reduced = reduce
			if previous ~= "" then
				previous = "NewView"
			end
		end,
		skip = function()
			skipped = true
		end,
	}
end
return Director
