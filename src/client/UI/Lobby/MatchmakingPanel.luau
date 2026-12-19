--[[
	The matchmaking window. Quick Play and the arena terminal both open this one panel, which shows
	the shared queue: players found, the minimum and target, the countdown, errors, and the buttons
	to join, cancel or hide it. Hiding it keeps the player in the queue.

	It only draws the view MatchmakingController gives it and reports button presses.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Style = require("./Style")
local Types = require(ReplicatedStorage.Shared.Types)

local Colors = Style.Colors
local Space = Style.Space

-- The fields of MatchmakingController.View this panel reads.
export type View = {
	status: "Idle" | "Queued" | "MatchFound",
	phase: string,
	queued: number,
	minPlayers: number,
	targetPlayers: number,
	maxPlayers: number,
	startsAt: number?,
	queuedAt: number?,
	isBusy: boolean,
	problem: string?,
}

export type Actions = {
	join: (source: Types.QueueSource) -> (),
	leave: () -> (),
	-- The panel closed itself, from its own button.
	onClosed: () -> (),
}

export type MatchmakingPanel = {
	open: (source: Types.QueueSource) -> (),
	close: () -> (),
	isOpen: () -> boolean,
	render: (view: View) -> (),
	focus: () -> (),
}

local MatchmakingPanel = {}

local function clock(seconds: number): string
	local whole = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", whole // 60, whole % 60)
end

function MatchmakingPanel.new(canvas: Frame, actions: Actions): MatchmakingPanel
	local source: Types.QueueSource = "QuickPlay"
	local lastView: View? = nil
	local isOpen = false
	local ticker: thread? = nil

	local sourceTag = Style.tag("QUICK PLAY", Colors.accentSoft)
	sourceTag.LayoutOrder = 1
	local status = Style.text("title", "READY TO COMPETE", { LayoutOrder = 2 })
	local count = Style.text("display", "0 / 12", {
		AutomaticSize = Enum.AutomaticSize.XY,
		LayoutOrder = 1,
		Size = UDim2.new(),
	})
	local countLabel = Style.text("overline", "PLAYERS IN QUEUE", {
		AutomaticSize = Enum.AutomaticSize.XY,
		LayoutOrder = 2,
		Size = UDim2.new(),
	})
	local bar = Style.progressBar(8)
	bar.frame.LayoutOrder = 4
	local minimumMark = Style.create("Frame", {
		Name = "Minimum",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Colors.warning,
		BorderSizePixel = 0,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(3, 16),
		ZIndex = 2,
		Parent = bar.frame,
	})
	local requirement = Style.text("caption", "", { LayoutOrder = 5 })
	local timer = Style.text("body", "", { LayoutOrder = 6, TextColor3 = Colors.text })
	local note = Style.text("caption", "", { LayoutOrder = 7, Visible = false })
	local problem = Style.text("body", "", {
		LayoutOrder = 8,
		TextColor3 = Colors.danger,
		Visible = false,
	})

	local function buttonSize(): UDim2
		return UDim2.new(0.5, -Space.s // 2, 0, Style.TOUCH_TARGET + 4)
	end
	local panel: MatchmakingPanel
	local findButton = Style.button("primary", {
		Name = "Find",
		LayoutOrder = 1,
		Size = buttonSize(),
		Text = "FIND MATCH",
	}, function()
		actions.join(source)
	end)
	local cancelButton = Style.button("danger", {
		Name = "Cancel",
		LayoutOrder = 1,
		Size = buttonSize(),
		Text = "CANCEL SEARCH",
		Visible = false,
	}, function()
		actions.leave()
	end)
	local secondary = Style.button("ghost", {
		Name = "Secondary",
		LayoutOrder = 2,
		Size = buttonSize(),
		Text = "CLOSE",
	}, function()
		panel.close()
		actions.onClosed()
	end)

	local window = Style.panel({
		Name = "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Colors.background,
		BackgroundTransparency = 0.02,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(480, 0),
	}, {
		Style.padding(Space.xl),
		Style.list(Space.m),
		Style.create("Frame", {
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			LayoutOrder = 0,
			Size = UDim2.fromScale(1, 0),
		}, {
			Style.list(Space.s, Enum.FillDirection.Horizontal),
			Style.text("overline", "SHOWDOWN MATCHMAKING", {
				AutomaticSize = Enum.AutomaticSize.XY,
				LayoutOrder = 0,
				Size = UDim2.new(),
			}),
			sourceTag,
		}),
		status,
		Style.create("Frame", {
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			LayoutOrder = 3,
			Size = UDim2.fromScale(1, 0),
		}, {
			Style.create("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0, Space.m),
				SortOrder = Enum.SortOrder.LayoutOrder,
				VerticalAlignment = Enum.VerticalAlignment.Bottom,
			}),
			count,
			countLabel,
		}),
		bar.frame,
		requirement,
		timer,
		note,
		problem,
		Style.create("Frame", {
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			LayoutOrder = 9,
			Size = UDim2.fromScale(1, 0),
		}, {
			Style.list(Space.s, Enum.FillDirection.Horizontal),
			findButton,
			cancelButton,
			secondary,
		}),
	})
	-- The canvas keeps clear of Roblox's top bar and a phone's notch, so the dimming reaches past it
	-- to cover the whole screen. fitDim sets its position and size.
	local dim = Style.create("Frame", {
		Name = "Dim",
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		ZIndex = 0,
	})
	-- Stops clicks reaching the menu behind it.
	local root = Style.create("TextButton", {
		Name = "Matchmaking",
		Active = true,
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Selectable = false,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		Visible = false,
		ZIndex = 10,
		Parent = canvas,
	}, { dim, window })

	local function fitDim()
		local scale = canvas:FindFirstChildWhichIsA("UIScale")
		local factor = if scale and scale.Scale > 0 then scale.Scale else 1
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		-- Screen coordinates start below the top bar, so the screen's top edge is at -inset.Y.
		local inset = GuiService:GetGuiInset()
		local corner = canvas.AbsolutePosition
		dim.Position = UDim2.fromOffset(-corner.X / factor, (-inset.Y - corner.Y) / factor)
		dim.Size = UDim2.fromOffset(camera.ViewportSize.X / factor, camera.ViewportSize.Y / factor)
	end
	canvas:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitDim)
	canvas:GetPropertyChangedSignal("AbsolutePosition"):Connect(fitDim)
	local windowScale = Style.create("UIScale", { Parent = window })

	local function updateTimer(view: View)
		local now = workspace:GetServerTimeNow()
		if view.status == "Queued" and view.startsAt then
			timer.Text = `Match starts in {clock(view.startsAt - now)}`
			timer.Visible = true
		elseif view.status == "Queued" and view.queuedAt then
			timer.Text = `Searching  •  {clock(now - view.queuedAt)}`
			timer.Visible = true
		else
			timer.Visible = false
		end
	end

	local function stopTicker()
		local running = ticker
		ticker = nil
		if running and running ~= coroutine.running() then
			task.cancel(running)
		end
	end

	local function startTicker()
		if ticker then
			return
		end
		ticker = task.spawn(function()
			while isOpen do
				local view = lastView
				if view then
					updateTimer(view)
				end
				task.wait(0.25)
			end
			ticker = nil
		end)
	end

	panel = {
		open = function(newSource)
			local view = lastView
			-- A player already queued keeps the source they joined with on screen.
			if not (view and view.status == "Queued") then
				source = newSource
			end
			sourceTag.Text = if source == "Terminal" then "ARENA TERMINAL" else "QUICK PLAY"
			if not isOpen then
				isOpen = true
				fitDim()
				root.Visible = true
				windowScale.Scale = 0.94
				Style.tween(windowScale, Style.Motion.medium, { Scale = 1 })
			end
			if view then
				panel.render(view)
			end
			startTicker()
			panel.focus()
		end,
		close = function()
			if not isOpen then
				return
			end
			isOpen = false
			root.Visible = false
			stopTicker()
			if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(root) then
				GuiService.SelectedObject = nil
			end
		end,
		isOpen = function()
			return isOpen
		end,
		render = function(view)
			lastView = view
			local queued = view.status == "Queued"
			local found = view.status == "MatchFound"
			local maxPlayers = math.max(view.maxPlayers, 1)

			status.Text = if found
				then "MATCH FOUND"
				elseif queued and view.phase == "Filling" then "MATCH STARTING SOON"
				elseif queued then "SEARCHING FOR PLAYERS"
				else "READY TO COMPETE"
			status.TextColor3 = if found then Colors.success else Colors.text
			count.Text = `{view.queued} / {view.maxPlayers}`
			bar.set(view.queued / maxPlayers)
			minimumMark.Position = UDim2.fromScale(view.minPlayers / maxPlayers, 0.5)
			local players = if view.minPlayers == 1 then "player" else "players"
			requirement.Text = `A Showdown needs at least {view.minPlayers} {players} and is best with `
				.. `{view.targetPlayers}–{view.maxPlayers}. It never starts with fewer than {view.minPlayers}.`
			updateTimer(view)

			note.Visible = found
			note.Text = "The Showdown itself arrives in the next milestone. For now the match is formed, "
				.. "then everyone stays in the lobby."
			problem.Text = view.problem or ""
			problem.Visible = view.problem ~= nil

			findButton.Visible = not queued and not found
			cancelButton.Visible = queued
			findButton.Text = if view.isBusy then "PLEASE WAIT…" else "FIND MATCH"
			cancelButton.Text = if view.isBusy then "PLEASE WAIT…" else "CANCEL SEARCH"
			Style.setEnabled(findButton, not view.isBusy)
			Style.setEnabled(cancelButton, not view.isBusy)
			secondary.Text = if queued then "HIDE" else "CLOSE"
			secondary.Size = if found
				then UDim2.new(1, 0, 0, Style.TOUCH_TARGET + 4)
				else buttonSize()
		end,
		focus = function()
			if not isOpen or UserInputService.PreferredInput ~= Enum.PreferredInput.Gamepad then
				return
			end
			GuiService.SelectedObject = if findButton.Visible
				then findButton
				elseif cancelButton.Visible then cancelButton
				else secondary
		end,
	}

	return panel
end

return MatchmakingPanel
