-- Optional, cosmetic practice route. No rewards or inventory depend on client pickup state.
local RS = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local Workshop = require(RS.Shared.Config.Workshop)
local Appearance = require(RS.Shared.Vehicles.VehicleAppearance)
local Sounds = require("../UI/UiSounds")
local Elements = require("../UI/Elements")
local Remote = require("../Network/RemoteClient")
local Types = require(RS.Shared.Types)
local Installation = require("./Installation")
local ShopRun = {}

type Order = {
	car: Model,
	draft: Types.VehicleBuild,
	original: Types.VehicleBuild,
	route: { string },
	index: number,
	marker: BillboardGui,
	label: TextLabel,
	cancel: TextButton,
	target: Part,
	restore: { [BasePart]: number },
	busy: boolean,
}
local order: Order? = nil

function ShopRun.status(): Order?
	return order
end
function ShopRun.active(): boolean
	return order ~= nil
end

local function finish(item: Order, build: Types.VehicleBuild)
	if order ~= item then
		return
	end
	order = nil
	Installation.stop()
	item.cancel:Destroy()
	item.marker:Destroy()
	item.target:Destroy()
	for part, value in item.restore do
		if part.Parent then
			part.LocalTransparencyModifier = value
		end
	end
	if item.car.Parent then
		Appearance.preview(item.car, build)
	end
end

function ShopRun.cancel()
	local item = order
	if item then
		finish(item, item.original)
		task.spawn(Remote.invoke, "WorkshopCase", "Clear")
	end
end

local function destination(item: Order): (Vector3, string)
	local station = Workshop.stations[item.route[item.index]]
	if not station then
		return item.car:GetPivot().Position + Vector3.yAxis * 3,
			string.format("Your bay %02d", tonumber(item.car:GetAttribute("BayNumber")) or 0)
	end
	return workspace.Garage:GetPivot():PointToWorldSpace(Vector3.new(station.x, 3, station.z)),
		station.label
end

local function reach(installing: boolean): number
	return if installing then 13 else 10
end
local function distance(item: Order): number
	local character = player.Character
	local position = destination(item)
	return if character then (character:GetPivot().Position - position).Magnitude else math.huge
end

function ShopRun.refresh(hud: any)
	local item = order
	if not item then
		return
	end
	if item.busy then
		return
	end
	local pos, title = destination(item)
	local installing = item.index > #item.route
	local d = distance(item)
	local near = d <= reach(installing)
	local count = #item.route
	item.target.Position = pos
	item.label.Text = title .. "  /  " .. tostring(math.floor(d)) .. " studs"
	item.marker.Enabled = not near
	hud.setCar(nil)
	hud.setAction(
		if not near then "Show destination" elseif installing then "Install all" else "Collect"
	)
	hud.setMessage(
		string.format(
			"%d/%d collected   •   %s",
			item.index - 1,
			count,
			if installing then "Return to your bay" else title
		)
	)
end

function ShopRun.start(
	screen: ScreenGui,
	car: Model,
	original: Types.VehicleBuild,
	draft: Types.VehicleBuild,
	hud: any
)
	if order or player:GetAttribute("MatchId") then
		return
	end
	local route = Workshop.route(original, draft)
	if #route == 0 then
		return
	end
	local target = Instance.new("Part")
	target.Name = "OrderDestination"
	target.Anchored = true
	target.CanCollide = false
	target.CanTouch = false
	target.CanQuery = false
	target.Transparency = 1
	target.Size = Vector3.one
	target.Parent = workspace
	local marker = Instance.new("BillboardGui")
	marker.Name = "PickupMarker"
	marker.Adornee = target
	marker.AlwaysOnTop = true
	marker.StudsOffsetWorldSpace = Vector3.yAxis * 5
	marker.Size = UDim2.fromOffset(216, 38)
	marker.Parent = screen
	local label = Elements.label({
		BackgroundTransparency = 0.08,
		BackgroundColor3 = Color3.fromRGB(11, 23, 37),
		TextColor3 = Color3.fromRGB(105, 225, 255),
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = marker,
	})
	local cancel = Elements.button({
		Name = "CancelRun",
		Text = "Cancel order",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 16),
		Size = UDim2.fromOffset(146, 46),
		Parent = screen,
	}, function()
		if order and not order.busy then
			ShopRun.cancel()
			hud.setMessage("Order cancelled")
		end
	end)
	local item: Order = {
		car = car,
		original = original,
		draft = draft,
		route = route,
		index = 1,
		marker = marker,
		label = label,
		target = target,
		cancel = cancel,
		restore = {},
		busy = false,
	}
	order = item
	-- The pending pieces remain opaque while the existing body becomes translucent.
	Appearance.preview(car, draft)
	local preview = car:FindFirstChild("Preview")
	for _, part in car:GetDescendants() do
		if
			part:IsA("BasePart")
			and not (preview and part:IsDescendantOf(preview))
			and part.LocalTransparencyModifier < 0.55
		then
			item.restore[part] = part.LocalTransparencyModifier
			part.LocalTransparencyModifier = if part:HasTag("Paintable") then 0.54 else 0.32
		end
	end
	ShopRun.refresh(hud)
end

function ShopRun.act(hud: any)
	local item = order
	if not item or item.busy or player:GetAttribute("MatchId") then
		return
	end
	local installing = item.index > #item.route
	if distance(item) > reach(installing) then
		local camera = workspace.CurrentCamera
		local character = player.Character
		if camera and character then
			local from = character:GetPivot().Position
			local delta = destination(item) - from
			local flat = Vector3.new(delta.X, 0, delta.Z)
			if flat.Magnitude > 0.1 then
				camera.CFrame = CFrame.lookAt(
					from - flat.Unit * 10 + Vector3.yAxis * 4,
					from + Vector3.yAxis * 1.5
				)
			end
		end
	elseif not installing then
		item.busy = true
		hud.setAction("Collecting...")
		local response = Remote.invoke("WorkshopCase", item.route[item.index])
		if order ~= item then
			return
		end
		item.busy = false
		if not response.ok then
			hud.setMessage("Move closer and try again")
			return
		end
		item.index += 1
		Sounds.play("Pickup")
	else
		item.busy = true
		item.cancel.Visible = false
		item.marker.Enabled = false
		hud.setAction("Installing...")
		if not player:GetAttribute("ReduceMotion") then
			local response = Remote.invoke("WorkshopCase", "Fit")
			if order ~= item then
				return
			end
			if not response.ok then
				item.busy = false
				item.cancel.Visible = true
				hud.setMessage("Stand beside your bay to install")
				ShopRun.refresh(hud)
				return
			end
			Installation.play(item.car, item.restore, hud)
		end
		if order ~= item then
			return
		end
		if player:GetAttribute("MatchId") then
			ShopRun.cancel()
			return
		end
		local draft = item.draft
		local result = Remote.invoke(
			"SetBuild",
			{ paint = draft.paint, parts = draft.parts, suspension = draft.suspension }
		)
		if order ~= item then
			return
		end
		finish(item, if result.ok then result.value else item.original)
		if not result.ok then
			task.spawn(Remote.invoke, "WorkshopCase", "Clear")
		end
		if result.ok then
			Sounds.play("Install")
		end
		hud.setMessage(if result.ok then "Order installed" else "Installation failed. Try again.")
		return
	end
	ShopRun.refresh(hud)
end
return ShopRun
