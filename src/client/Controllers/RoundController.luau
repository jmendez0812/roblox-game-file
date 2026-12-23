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
local Director = require("./ShowdownDirector")
local ShowHUD = require("../UI/ShowdownHUD")
local Controls = require("./CharacterControls")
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
	return Style.button(if w == 64 then "secondary" else "primary", {
		Name = name,
		Text = title,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, 48),
		TextSize = 17,
		Parent = parent,
	}, fn)
end

function RoundController.start(
	screen: ScreenGui,
	transition: (boolean) -> (),
	settings: any,
	canWatch: () -> boolean
)
	local director: any = nil
	local watching = false
	local invite: TextButton? = nil
	local function leave()
		watching = false
		if director then
			director.stop()
			director = nil
		end
		Controls.setEnabled(true)
		transition(false)
	end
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
		local feed = RS:GetAttribute("ShowdownLive")
		local previous = current
		if raw or not feed then
			watching = false
		end
		local snapshot = raw or (if watching then feed else nil)
		current = if snapshot then Http:JSONDecode(snapshot) else nil
		local state = current
		local phase = state and state.phase
		local presenting = phase == "Intro"
			or phase == "Showcase"
			or phase == "Vote"
			or phase == "Results"
		if
			director
			and (
				not presenting
				or not previous
				or previous.id ~= state.id
				or previous.spectator ~= state.spectator
			)
		then
			director.stop()
			director = nil
		end
		screen:ClearAllChildren()
		invite = nil
		clock = nil
		card = nil
		if not state then
			if previous then
				Editor.setBlocked(false, "Round")
				leave()
			end
			if feed and not player:GetAttribute("MatchId") then
				invite = Style.button("secondary", {
					Name = "WatchShow",
					Text = "WATCH LIVE",
					TextSize = 16,
					Size = UDim2.fromOffset(148, 44),
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -18, 0, 68),
					Visible = canWatch(),
					Parent = screen,
				}, function()
					if
						canWatch()
						and not player:GetAttribute("MatchId")
						and RS:GetAttribute("ShowdownLive")
					then
						watching = true
						render()
					end
				end)
			end
			return
		end
		if not previous then
			transition(true)
		end
		if state.spectator then
			Controls.setEnabled(false)
		end
		local building = phase == "Build"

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
		local voting = phase == "Vote"
			and not state.spectator
			and state.slot ~= state.show
			and not state.voted
		if presenting then
			if not director then
				director = Director.new()
			end
			local view = ShowHUD(root, state, voting, function()
				if director then
					director.skip()
				end
			end, function()
				watching = false
				render()
			end, settings.reduceMotion)
			clock = view.clock
			director.play(state, view, settings.reduceMotion)
			if not voting then
				return
			end
		else
			label(root, "AUTOMOTIVE   /   SHOWDOWN", 26, 14, 320, 30, 16, blue)
			clock = label(root, "", 765, 10, 112, 40, 24, light)
		end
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
			local list = Instance.new("ScrollingFrame")
			list.Position = UDim2.fromOffset(0, 193)
			list.Size = UDim2.fromOffset(890, 228)
			list.BackgroundTransparency = 1
			list.BorderSizePixel = 0
			list.ScrollBarThickness = 6
			list.CanvasSize = UDim2.fromOffset(0, math.ceil(#ids / 3) * 112)
			list.Parent = root
			for i, id in ids do
				local row = math.floor((i - 1) / 3)
				local columns = math.min(3, #ids - row * 3)
				local x = 43 + (3 - columns) * 138 + ((i - 1) % 3) * 276
				local y = 15 + row * 112
				local pick = button(
					list,
					"Select_" .. id,
					Vehicles[id].displayName,
					x,
					y,
					262,
					function()
						send("Select", id)
					end
				)
				label(list, Vehicles[id].category, x, y + 49, 262, 36, 17, light)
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
		elseif voting then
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
								b.TextColor3 = if index == n then mint else light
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
			local titles: any = {
				Loading = "Getting your cars ready",
				Locked = "Builds locked",
				Return = "Returning to showroom",
			}
			label(root, state.message or titles[phase] or "Showdown", 45, 155, 810, 175, 34, light)
		end
	end
	player:GetAttributeChangedSignal("RoundState"):Connect(render)
	RS:GetAttributeChangedSignal("ShowdownLive"):Connect(function()
		if not player:GetAttribute("RoundState") and not player:GetAttribute("MatchId") then
			render()
		end
	end)
	player:GetAttributeChangedSignal("MatchId"):Connect(function()
		if not player:GetAttribute("RoundState") then
			render()
		end
	end)
	player.CharacterRemoving:Connect(function()
		if watching then
			watching = false
			render()
		end
	end)
	Run.Heartbeat:Connect(function()
		if invite then
			invite.Visible = canWatch()
		end
		if clock and current then
			local seconds = math.max(0, math.ceil(current.deadline - workspace:GetServerTimeNow()))
			clock.Text = string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
		end
	end)
	render()
end

return RoundController
