-- RoundState is an atomic server snapshot. The client only presents it and submits choices.
local RS = game:GetService("ReplicatedStorage")
local Http = game:GetService("HttpService")
local Run = game:GetService("RunService")
local player = game:GetService("Players").LocalPlayer
local Vehicles = require(RS.Shared.Config.VehicleConfig)
local Themes = require(RS.Shared.Config.ThemeConfig)
local Style = require("../UI/Lobby/Style")
local Remote = require("../Network/RemoteClient")
local Editor = require("./CustomizationController")
local Stage = require("./ShowroomStage")
local RoundController = {}
local blue = Color3.fromRGB(83, 210, 255)
local mint = Color3.fromRGB(88, 241, 179)
local light = Color3.fromRGB(236, 243, 255)
local dark = Color3.fromRGB(10, 15, 24)

local function label(
	parent: Instance,
	text: string,
	x: number,
	y: number,
	w: number,
	h: number,
	size: number,
	color: Color3
): TextLabel
	return Style.text("heading", text, {
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		TextSize = size,
		TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextWrapped = true,
		Parent = parent,
	})
end

local function button(
	parent: Instance,
	name: string,
	title: string,
	x: number,
	y: number,
	w: number,
	fn: () -> ()
): TextButton
	return Style.button("primary", {
		Name = name,
		Text = title,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, 48),
		TextSize = 17,
		Parent = parent,
	}, fn)
end

local function panel(parent: Frame, x: number, y: number, w: number, h: number)
	local back = Instance.new("Frame")
	back.Position = UDim2.fromOffset(x, y)
	back.Size = UDim2.fromOffset(w, h)
	back.BackgroundColor3 = dark
	back.BackgroundTransparency = 0.12
	back.Parent = parent
	Style.corner(14).Parent = back
end

-- Use the persistent showroom's real lights. Only this viewer sees the anonymous entry.
local stopDisplay: (() -> ())? = nil
local function display(parent: Frame, id: string, slot: number, small: boolean, reduced: boolean)
	if small then
		panel(parent, 470, 102, 420, 348)
	end
	local rect = Instance.new("Frame")
	rect.Name = "Entry"
	rect.BackgroundTransparency = 1
	rect.Position = UDim2.fromOffset(26, 106)
	rect.Size = UDim2.fromOffset(if small then 440 else 848, 340)
	rect.Parent = parent
	task.spawn(function()
		local folder = RS:WaitForChild(id, 8)
		local source = folder and folder:WaitForChild(tostring(slot), 6)
		local camera = workspace.CurrentCamera
		if not source or not source:IsA("Model") or not rect.Parent or not camera then
			return
		end
		local stage = workspace.Showroom.Display
		local mount = stage.CarMount
		local axis = mount.CFrame * CFrame.new(0, mount.Size.Y / 2, 0)
		local featured = stage:FindFirstChild("FeaturedCar")
		if featured then
			featured.Parent = nil
		end
		local model = source:Clone()
		model.Name = "ShowdownEntry"
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = true
				part.CanCollide = false
				part.CanQuery = false
				part.CanTouch = false
			end
		end
		local _, size = model:GetBoundingBox()
		Stage.ground(model)
		local restore = Stage.clearSightline()
		local angle = -0.65
		model:PivotTo(axis * CFrame.Angles(0, angle, 0))
		model.Parent = workspace
		local oldType, oldFrame, oldFocus, oldFov =
			camera.CameraType, camera.CFrame, camera.Focus, camera.FieldOfView
		camera.CameraType = Enum.CameraType.Scriptable
		local focus = axis * CFrame.new(0, size.Y * 0.5, 0)
		local eye = focus.Position + Vector3.new(0, 5, -27)
		local base = CFrame.lookAt(eye, focus.Position)
		camera.Focus = focus
		local function update(dt: number)
			if not reduced then
				angle -= dt * 0.35
				model:PivotTo(axis * CFrame.Angles(0, angle, 0))
			end
			-- Fit the entire rotation inside the available voting area, including UI scaling.
			local view = camera.ViewportSize
			local area = rect.AbsoluteSize
			if math.min(area.X, area.Y, view.Y) <= 0 then
				return
			end
			local offset = rect.AbsolutePosition + (area - view) / 2
			local units = math.max(size.Magnitude * 1.24 / area.X, (size.Y + 5) / area.Y)
			camera.FieldOfView = math.clamp(
				math.deg(2 * math.atan(units * view.Y / (2 * (eye - focus.Position).Magnitude))),
				15,
				110
			)
			camera.CFrame = base * CFrame.new(-offset.X * units, offset.Y * units, 0)
		end
		update(0)
		local connection = Run.RenderStepped:Connect(update)
		stopDisplay = function()
			restore()
			connection:Disconnect()
			model:Destroy()
			if featured then
				featured.Parent = stage
			end
			camera.CFrame = oldFrame
			camera.Focus = oldFocus
			camera.FieldOfView = oldFov
			camera.CameraType = oldType
		end
	end)
end

function RoundController.start(screen: ScreenGui, transition: (boolean) -> (), settings: any)
	local current: any = nil
	local clock: TextLabel? = nil
	local card: Frame? = nil
	local function fit()
		if not card then
			return
		end
		local size = screen.AbsoluteSize
		local scale = card:FindFirstChildOfClass("UIScale")
		if scale then
			scale.Scale = if current.phase == "Build"
				then math.clamp(
					(if size.X > size.Y then size.X - 335 else size.X) / 336,
					0.55,
					1.18
				)
				else math.min(size.X / 900, size.Y / 520, 1.6)
		end
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	local function render()
		local raw = player:GetAttribute("RoundState")
		local previous = current
		current = if raw then Http:JSONDecode(raw) else nil
		local state = current
		if stopDisplay then
			stopDisplay()
			stopDisplay = nil
		end
		screen:ClearAllChildren()
		clock = nil
		card = nil
		if not state then
			if previous then
				Editor.setBlocked(false, "Round")
				transition(false)
			end
			return
		end
		if not previous then
			transition(true)
		end
		local phase = state.phase
		local building = phase == "Build"
		local presenting = phase == "Showcase" or phase == "Vote" or phase == "Results"
		Editor.setBlocked(not building or state.ready == true, "Round")
		local theme = Themes[state.theme]
		local background = Instance.new("Frame")
		background.Size = UDim2.fromScale(1, 1)
		background.BackgroundColor3 = dark
		background.BackgroundTransparency = if building or presenting then 1 else 0.04
		background.BorderSizePixel = 0
		background.Active = not building
		background.Parent = screen
		local root = Instance.new("Frame")
		root.Name = phase
		root.Size = if building then UDim2.fromOffset(326, 118) else UDim2.fromOffset(900, 520)
		root.BackgroundColor3 = Color3.fromRGB(16, 23, 35)
		root.AnchorPoint = if building then Vector2.zero else Vector2.new(0.5, 0.5)
		root.Position = if building then UDim2.fromOffset(6, 6) else UDim2.fromScale(0.5, 0.5)
		root.Parent = background
		Style.corner(16).Parent = root
		if presenting then
			root.BackgroundTransparency = 1
			panel(root, 10, 2, 880, 96)
			if phase ~= "Vote" or state.slot == state.show or state.voted then
				panel(root, 90, 452, 720, 58)
			end
		else
			Style.stroke(Color3.fromRGB(40, 95, 135), 1).Parent = root
		end
		Instance.new("UIScale").Parent = root
		card = root
		fit()
		local errorText = label(
			root,
			"",
			0,
			if building then 118 else 485,
			if building then 326 else 900,
			28,
			16,
			Color3.fromRGB(255, 141, 145)
		)
		local pending = false
		local function send(command: string, value: any)
			if pending or current ~= state then
				return
			end
			pending = true
			local result = Remote.invoke("RoundAction", state.id, command, value)
			pending = false
			if current == state and not result.ok then
				errorText.Text = "Could not submit. Try again."
			end
		end
		if building then
			label(root, theme.displayName, 4, 5, 235, 34, 19, blue)
			clock = label(root, "", 238, 5, 84, 34, 22, light)
			if state.ready then
				label(root, "Locked in • Waiting for other builders", 4, 40, 318, 58, 17, mint)
			else
				button(root, "LockBuild", "APPLY & READY", 12, 43, 302, function()
					if Editor.commitRound() then
						send("Ready", nil)
					else
						errorText.Text = "Check your changes and try again."
					end
				end)
				label(root, "Only applied edits count at timeout", 0, 92, 326, 22, 14, light)
				task.spawn(function()
					while current == state and not Editor.openRound(state.vehicle) do
						task.wait(0.2)
					end
				end)
			end
			return
		end
		label(root, "AUTOMOTIVE   /   SHOWDOWN", 26, 14, 320, 30, 16, blue)
		clock = label(root, "", 765, 10, 112, 40, 24, light)
		if phase == "Theme" then
			label(root, "THEME REVEAL", 0, 128, 900, 42, 22, mint)
			label(root, theme.displayName, 0, 188, 900, 88, 54, light)
			label(root, theme.description, 70, 292, 760, 88, 25, blue)
		elseif phase == "Select" then
			label(root, "Choose your car", 0, 55, 900, 65, 38, light)
			label(
				root,
				theme.displayName .. "   /   Competition loaners",
				0,
				126,
				900,
				38,
				20,
				blue
			)
			local ids = {}
			for id in Vehicles do
				table.insert(ids, id)
			end
			table.sort(ids)
			for i, id in ids do
				local x = if i <= 3 then 43 + (i - 1) * 276 else 181 + (i - 4) * 276
				local y = if i <= 3 then 208 else 320
				local pick = button(
					root,
					"Select_" .. id,
					Vehicles[id].displayName,
					x,
					y,
					262,
					function()
						send("Select", id)
					end
				)
				label(root, Vehicles[id].category, x, y + 49, 262, 36, 17, light)
				if state.vehicle then
					Style.setEnabled(pick, false)
				end
			end
			label(
				root,
				if state.vehicle
					then Vehicles[state.vehicle].displayName .. " selected • Waiting for other players"
					else "No selection? You’ll start with the Hoshi RS.",
				10,
				430,
				880,
				46,
				19,
				mint
			)
		elseif phase == "Showcase" or phase == "Vote" then
			local voting = phase == "Vote" and state.slot ~= state.show and not state.voted
			label(
				root,
				`BUILD {state.show} / {state.count}     •     {theme.displayName}`,
				0,
				49,
				900,
				46,
				26,
				light
			)
			display(root, state.id, state.show, voting, settings.reduceMotion)
			if voting then
				local values: any = { slot = state.show }
				for row, key in { "style", "theme", "creativity" } do
					local y = 104 + (row - 1) * 92
					label(root, string.upper(key), 488, y, 380, 34, 18, blue)
					local buttons: { TextButton } = {}
					for n = 1, 5 do
						buttons[n] = button(
							root,
							key .. n,
							tostring(n),
							500 + (n - 1) * 73,
							y + 36,
							64,
							function()
								values[key] = n
								for index, b in buttons do
									b.Text = if index == n then "✓ " .. index else tostring(index)
								end
								errorText.Text = ""
							end
						)
					end
				end
				button(root, "SubmitVote", "SUBMIT RATINGS", 500, 398, 356, function()
					if values.style and values.theme and values.creativity then
						send("Vote", values)
					else
						errorText.Text = "Choose one rating in each row."
					end
				end)
			else
				label(
					root,
					if state.slot == state.show
						then "YOUR BUILD   •   No self-voting"
						elseif state.voted then "VOTE RECORDED"
						else "Ratings open after the reveal",
					0,
					448,
					900,
					48,
					20,
					mint
				)
			end
		elseif phase == "Results" then
			local best = state.rows[1]
			local tied = state.rows[2] and state.rows[2].score == best.score
			label(
				root,
				if state.message
					then state.message
					elseif tied then "Shared first place"
					else best.name .. " wins!",
				0,
				44,
				900,
				55,
				32,
				light
			)
			display(root, state.id, best.slot, true, settings.reduceMotion)
			for i, row in state.rows do
				local text = if row.count == 0
					then "No votes"
					else string.format("%.2f / 5", row.score / 100)
				label(
					root,
					`#{row.rank}    {row.name}     {text}`,
					470,
					110 + (i - 1) * 27,
					420,
					27,
					18,
					if row.slot == state.slot then mint else light
				)
			end
			label(root, "Unranked   •   Returning to the showroom", 0, 450, 900, 52, 20, blue)
		else
			local titles: any = {
				Loading = "Getting your cars ready",
				Locked = "Builds locked",
				Return = "Returning to showroom",
			}
			label(root, state.message or titles[phase] or "Showdown", 45, 155, 810, 175, 34, light)
		end
	end
	player:GetAttributeChangedSignal("RoundState"):Connect(render)
	Run.Heartbeat:Connect(function()
		if clock and current then
			local seconds = math.max(0, math.ceil(current.deadline - workspace:GetServerTimeNow()))
			clock.Text = string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
		end
	end)
	render()
end

return RoundController
