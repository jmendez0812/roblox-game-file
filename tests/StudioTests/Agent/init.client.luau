--[[
	The player's side of the Studio tests. It does what the server's tests ask for, using the game's
	own controls, prompts, remotes and buttons, and answers with what happened.
]]

local LogService = game:GetService("LogService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- First, because it has to see every button being made.
local Buttons = require("@self/Buttons")
Buttons.watch()

local errors: { string } = {}
LogService.MessageOut:Connect(function(text, kind)
	-- "[Roblox]" marks Roblox's own interface, which fails by itself with the made-up players of a
	-- local multiplayer test. So does ChatScript, which Roblox adds to every player.
	local isOurs = string.sub(text, 1, #"[Roblox]") ~= "[Roblox]"
		and not string.find(text, "PlayerScripts.ChatScript", 1, true)
	if kind == Enum.MessageType.MessageError and isOurs then
		table.insert(errors, text)
	end
end)

-- Studio drops to about 5 frames a second when its window is not the active one. Cars then move too
-- little and bounce, so nothing measured meanwhile counts. One long frame alone is only a hitch.
local SLOW_FRAME = 1 / 20
local SLOW_FRAMES = 3
local lastFrame = os.clock()
local lastQuick, slowUntil = lastFrame, lastFrame
local slowFrames, longestSlow = 0, 0
RunService.PreRender:Connect(function()
	local now = os.clock()
	if now - lastFrame > SLOW_FRAME then
		slowFrames += 1
		slowUntil = now
		if slowFrames >= SLOW_FRAMES then
			longestSlow = math.max(longestSlow, now - lastQuick)
		end
	else
		slowFrames, lastQuick = 0, now
	end
	lastFrame = now
end)

local Car = require("@self/Car")
local link = ReplicatedStorage:WaitForChild("StudioTestLink", math.huge) :: any

local suites: { [string]: { [string]: (test: any, options: any) -> () } } = {
	drive = require("@self/DriveTests"),
	garage = require("@self/GarageDriving"),
	lobby = require("@self/LobbyTests"),
	toolkit = require("@self/ToolkitTests"),
}

local actions: { [string]: (...any) -> any } = {
	inspectPaint = function(carName)
		local car = workspace.Vehicles[carName]
		local panel = car.Body.Paint
		local camera = workspace.CurrentCamera
		local previous = camera.CFrame
		local offset = Vector3.new(0, 1, -11)
		RunService:BindToRenderStep("InspectPaint", Enum.RenderPriority.Last.Value, function()
			camera.CFrame =
				CFrame.lookAt(car:GetPivot():PointToWorldSpace(offset), car:GetPivot().Position)
		end)
		task.wait(0.55)
		local first = panel.Color
		offset = Vector3.new(11, 1, 0)
		task.wait(0.55)
		local second = panel.Color
		RunService:UnbindFromRenderStep("InspectPaint")
		camera.CFrame = previous
		if not panel:GetAttribute("Pearl") or first == second then
			return tostring(first) .. " => " .. tostring(second)
		end
		return "ok"
	end,
	carDetails = function(carName)
		local car = workspace.Vehicles:WaitForChild(carName, 4)
		-- The dev spawn command leaves the camera in the lobby. Move inside
		-- the same proximity budget as a player inspecting their own wheel.
		local camera = workspace.CurrentCamera
		local previous = camera.CFrame
		RunService:BindToRenderStep("InspectWheel", Enum.RenderPriority.Last.Value, function()
			local target = car:GetPivot().Position
			camera.CFrame = CFrame.lookAt(target + Vector3.new(10, 3, -8), target)
		end)
		local function finish(value)
			RunService:UnbindFromRenderStep("InspectWheel")
			camera.CFrame = previous
			return value
		end
		local deadline = os.clock() + 3
		repeat
			for _, folder in workspace:GetChildren() do
				if folder.Name == "VehicleDetail" and folder:GetAttribute("Vehicle") == carName then
					local counts = {}
					for _, p in folder:GetChildren() do
						if p.CanCollide or p.CanQuery or p.CanTouch or not p.Anchored then
							return finish("unsafe")
						end
						if p.Name == "Rotor" then
							local nearest = math.huge
							for _, mount in car.PrimaryPart:GetChildren() do
								if mount:IsA("Attachment") and mount.Name:match("Wheel$") then
									nearest = math.min(
										nearest,
										(mount.WorldPosition - p.Position).Magnitude
									)
								end
							end
							if nearest > 0.08 then
								return finish("rotor off center")
							end
						end
						counts[p.Name] = (counts[p.Name] or 0) + 1
					end
					local meshes = 0
					for _, part in car:GetDescendants() do
						if part:IsA("MeshPart") then
							if part:GetAttribute("PreviewMesh") then
								if not part:GetAttribute("PreviewReady") then
									return finish(
										"unloaded GLB " .. part:GetAttribute("PreviewMesh")
									)
								end
							elseif part.MeshId == "" then
								return finish("missing mesh " .. part.Name)
							end
							meshes += 1
						end
					end
					counts.Meshes = meshes
					return finish(counts)
				end
			end
			task.wait(0.1)
		until os.clock() > deadline
		return finish(
			"no detail, distance "
				.. (camera.CFrame.Position - car:GetPivot().Position).Magnitude
				.. " tagged "
				.. tostring(car:HasTag("ShowdownVehicle"))
				.. " body "
				.. tostring(car:FindFirstChild("Paint", true))
		)
	end,
	liftView = function(bayName, carName, y, height)
		local rig = workspace.Garage.Bays[bayName].HydraulicLift
		local car = workspace.Vehicles[carName]
		local function synced()
			return rig:GetAttribute("State") == "Raised"
				and math.abs(car:GetPivot().Y - y - height) < 0.15
				and math.abs(rig.Carriage.Crosshead.Position.Y - 0.64 - y - height) < 0.2
		end
		local deadline = os.clock() + 1
		while not synced() and os.clock() < deadline do
			task.wait()
		end
		return if synced() then "ok" else "out of sync"
	end,
	workView = function(name, owner)
		local actor = if owner then workspace[owner] else game.Players.LocalPlayer.Character
		local tool = actor:WaitForChild(name, 1)
		if tool and actor:FindFirstChild("RightHand") then
			if not tool:GetAttribute("ArmIK") then
				return "missing IK"
			end
			local tip = tool:FindFirstChild("Bit")
				or tool:FindFirstChild("Socket")
				or tool:FindFirstChild("Air")
			if not tip then
				return "missing tip"
			end
			local stamp = actor:GetAttribute("FittingAt")
			while tool.Parent and workspace:GetServerTimeNow() - stamp < 0.87 do
				task.wait()
			end
			local target = actor:GetAttribute("WorkTarget")
			if not target then
				return "lost target"
			end
			local distance = (tip.Position - target).Magnitude
			print("Workshop reach", actor:GetAttribute("WorkKind"), distance)
			if distance ~= distance or distance > (if name == "SprayGun" then 1.65 else 1.12) then
				return "missed mount"
			end
		end
		return if tool and tool:FindFirstChildWhichIsA("WeldConstraint", true)
			then "ok"
			else "missing"
	end,
	broadcastView = function()
		local stage = workspace:FindFirstChild("ShowdownStudio")
		local gui = game.Players.LocalPlayer.PlayerGui.Showdown
		local title = gui:FindFirstChild("Headline", true)
		local detail = gui:FindFirstChild("BuildDetail", true)
		local cam = workspace.CurrentCamera
		if not stage then
			return {
				clean = not workspace:FindFirstChild("ShowdownEntry")
					and not workspace:FindFirstChild("ComparisonEntry"),
				camera = cam.CameraType.Name,
				level = cam.CFrame.Y,
			}
		end
		local room = stage:FindFirstChild("Room")
		local count = 0
		local brightness = 0
		for _, p in stage:GetDescendants() do
			if p:IsA("SpotLight") then
				count += 1
				brightness += p.Brightness
			end
		end
		return {
			shot = stage:GetAttribute("Shot"),
			detail = detail and detail.Text,
			skip = stage:GetAttribute("Skipped"),
			second = workspace:FindFirstChild("ComparisonEntry") ~= nil,
			heading = title and title.Text,
			lights = count,
			brightness = brightness,
			sound = room and room.IsLoaded and room.Playing,
			level = cam.CFrame.Y,
			parts = #stage:GetDescendants(),
			vote = gui:FindFirstChild("SubmitVote", true) ~= nil,
		}
	end,
	roundButtons = function(names)
		local gui = game:GetService("Players").LocalPlayer.PlayerGui
		for _, name in names do
			if name == "EquipTablet" then
				local user = game.Players.LocalPlayer
				local device = user.Backpack:WaitForChild("Tablet", 4)
				if not device then
					return "Missing tablet"
				end
				user.Character.Humanoid:EquipTool(device)
				task.wait(0.3)
				if not user.Character:WaitForChild("HeldTablet", 2) then
					return "Physical tablet missing"
				end
				if not gui.Customization.WorkOrder.Visible then
					return "Order hidden"
				end
			elseif name == "WatchFit" then
				local car = workspace.Vehicles:FindFirstChildOfClass("Model")
				local exhaust = car.Preview.Exhaust:FindFirstChildWhichIsA("Weld", true)
				local fit = exhaust.C0
				local moved = false
				local motion = exhaust:GetPropertyChangedSignal("C0"):Connect(function()
					if (exhaust.C0.Position - fit.Position).Magnitude > 1 then
						moved = true
					end
				end)
				local driver = false
				local actor = game.Players.LocalPlayer.Character
				local motionCheck = RunService.RenderStepped:Connect(function()
					if actor:FindFirstChild("SocketDriver") then
						driver = true
					end
				end)
				local saw = false
				local listener = workspace.ChildAdded:Connect(function(v)
					if v.Name == "FitmentScan" then
						saw = true
					end
				end)
				Buttons.press(gui, "MainAction", 7)
				listener:Disconnect()
				motion:Disconnect()
				motionCheck:Disconnect()
				if not driver then
					return "Driver missing, scan=" .. tostring(saw) .. ", weld=" .. tostring(moved)
				end
				-- The remote response can arrive before the replicated attribute clears.
				local deadline = os.clock() + 0.55
				while actor:FindFirstChild("SocketDriver") and os.clock() < deadline do
					task.wait()
				end
				if actor:FindFirstChild("SocketDriver") then
					return "Driver stuck after fitting"
				end
				if not moved then
					return "Exhaust did not move into position"
				end
				if
					not saw
					or workspace:FindFirstChild("FitmentScan")
					or workspace.CurrentCamera.CameraType ~= Enum.CameraType.Custom
				then
					return "Fitment camera or effects did not complete"
				end
			elseif name == "Entry" then
				local view = gui.Showdown:FindFirstChild("Entry", true)
				local entry = workspace:FindFirstChild("ShowdownEntry")
				if
					not view
					or not entry
					or not entry:IsA("Model")
					or workspace.CurrentCamera.CameraType ~= Enum.CameraType.Scriptable
					or not workspace:FindFirstChild("ShowdownStudio")
					or not entry.PrimaryPart.Anchored
					or entry.PrimaryPart.CanCollide
				then
					return "No showcase model"
				end
			else
				local ok, message = pcall(Buttons.press, gui, name, 7)
				if not ok then
					return tostring(message)
				end
			end
		end
		return "ok"
	end,
	enter = Car.enter,
	waitForCar = Car.waitFor,
	errors = function()
		-- Deferred signals: the newest may not have arrived yet.
		task.wait()
		return errors
	end,
	forgetErrors = function()
		table.clear(errors)
		Car.press({})
		return true
	end,
	-- How long the game has run at full speed, and the longest slow stretch since "forgetSlow".
	speed = function()
		local now = os.clock()
		return { quick = if slowFrames > 0 then 0 else now - slowUntil, slow = longestSlow }
	end,
	forgetSlow = function()
		longestSlow = 0
		return true
	end,
	press = function(controls)
		Car.press(controls)
		return true
	end,
	leave = Car.leave,
	invoke = function(name: string, ...)
		return Car.invoke(name, ...)
	end,
	-- "garage.lift" runs the test "lift" of that suite here.
	test = function(name: string, options: any)
		local checks: { { isOk: boolean, text: string } } = {}
		local stopped, skipped = {}, nil
		local test = {
			check = function(isOk: boolean, text: string): boolean
				table.insert(checks, { isOk = isOk == true, text = text })
				return isOk == true
			end,
			need = function(isOk: boolean, text: string)
				table.insert(checks, { isOk = isOk == true, text = text })
				if not isOk then
					error(stopped, 0)
				end
			end,
			skip = function(reason: string)
				skipped = reason
				error(stopped, 0)
			end,
		}
		local suite, part = string.match(name, "^(%l+)%.(.+)$")
		local run = suites[suite :: string][part :: string]
		local succeeded, problem = pcall(run, test, options)
		Car.press({})
		return {
			checks = checks,
			skipped = skipped,
			problem = if succeeded or problem == stopped then nil else tostring(problem),
		}
	end,
}

link.Ask.OnClientEvent:Connect(function(id: number, name: string, ...: any)
	link.Answer:FireServer(id, actions[name](...))
end)
link.Answer:FireServer("ready")
