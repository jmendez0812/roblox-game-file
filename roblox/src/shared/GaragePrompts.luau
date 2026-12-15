--!strict
--[[
	GaragePrompts — a ProximityPrompt on every interactive prop.

	Every GarageLayout.props entry with a `prompt` (Stage 3 + the Stage 4 prompt
	pass: "Run Dyno Pull", "Order Coffee", "Browse Rims", "Inspect Front Bumper",
	"Customize Car" on the player spawn lifts ...) gets an invisible anchor Part
	(GaragePrompt_<prop>) at the prop's front, at chest height, holding a
	ProximityPrompt: ActionText = prompt, ObjectText = prompt_object. Positions
	come from the layout, so it works on the Part blockout AND the imported .glb.

	Server Script (or command bar to preview the prompts in Edit mode):
		local G = game.ReplicatedStorage.Garage
		local Prompts = require(G.GaragePrompts)
		Prompts.attach(garage)
		Prompts.listen(garage)        -- server only: dispatch Triggered to handlers

	Handlers: Prompts.on("Order Coffee", function(player, info) ... end)
	info = { prop = "PRP_Lounge_BarCounter_01", def = "BarCounter", room = "Lounge",
	         action = "Order Coffee", object = "Cafe", model = <Instance?>, prompt = <ProximityPrompt> }
	Actions without a handler fire the RemoteEvent ReplicatedStorage.GarageAction
	(created on demand) to that player with (action, info.prop, info.def), so a
	client UI can open the matching shop/menu. Built in: "Run Dyno Pull" flashes the
	console beacon and shakes the hero car on the rollers for 8 s (attribute
	DynoRunning on the DynoBay model while it runs).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Layout = require(script.Parent.GarageLayout)

local GaragePrompts = {}

export type Info = {
	prop: string,
	def: string,
	room: string,
	action: string,
	object: string,
	model: Instance?,
	prompt: ProximityPrompt,
}
export type Options = {
	maxDistance: number?, -- default 10 (cars/lifts 14)
	holdDuration: number?, -- default 0 (dyno pull / customize 0.4)
	requiresLineOfSight: boolean?, -- default false (props are cluttered)
	folderName: string?, -- default "Prompts"
}

local handlers: { [string]: (Player, Info) -> () } = {}
local LONG = { lift = true, hero_car = true, dyno = true, booth = true }
local HOLD = { ["Run Dyno Pull"] = true, ["Customize Car"] = true, ["Start Paint Job"] = true }

local function v3(t: { number }): Vector3
	return Vector3.new(t[1], t[2], t[3])
end

function GaragePrompts.on(action: string, fn: (Player, Info) -> ())
	handlers[action] = fn
end

function GaragePrompts.attach(garage: Model, options: Options?): Folder
	local opts: Options = options or {}
	local folderName = opts.folderName or "Prompts"
	local old = garage:FindFirstChild(folderName)
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = folderName
	local origin = garage:GetPivot()

	for _, pr in (Layout :: any).props or {} do
		if not pr.prompt then
			continue
		end
		-- anchor: AABB centre pushed to the prop's front face, chest height. The
		-- front is Blender local -Y = Roblox local +Z (the back, local -Z, faces its wall)
		local yawCF = CFrame.Angles(0, math.rad(pr.yaw), 0)
		local front = yawCF:VectorToWorldSpace(Vector3.zAxis)
		local size = v3(pr.size)
		local c = v3(pr.center)
		local reach = math.abs(front.X) * size.X / 2 + math.abs(front.Z) * size.Z / 2
		local y = math.clamp(c.Y + size.Y / 2, 1.5, 4.5)
		local pos = Vector3.new(c.X, y, c.Z) + front * math.max(reach - 0.5, 0)
		if pr.kind == "lift" or pr.kind == "hero_car" or pr.kind == "dyno" then
			pos = Vector3.new(c.X, 3, c.Z) -- centre of the car / lift
		end

		local p = Instance.new("Part")
		p.Name = "GaragePrompt_" .. pr.name
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Transparency = 1
		p.Size = Vector3.new(0.4, 0.4, 0.4)
		p.CFrame = origin * CFrame.new(pos)

		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "GaragePrompt"
		prompt.ActionText = pr.prompt
		prompt.ObjectText = pr.prompt_object or ""
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		if pr.prompt == "Customize Car" then
			-- A player's own car stands here and offers "Drive" on E: use other keys, and show
			-- this prompt above that one.
			prompt.KeyboardKeyCode = Enum.KeyCode.F
			prompt.GamepadKeyCode = Enum.KeyCode.DPadUp
			prompt.UIOffset = Vector2.new(0, -90)
		end
		prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
		prompt.RequiresLineOfSight = opts.requiresLineOfSight == true
		prompt.MaxActivationDistance = opts.maxDistance or (if LONG[pr.kind] then 14 else 10)
		prompt.HoldDuration = opts.holdDuration or (if HOLD[pr.prompt] then 0.4 else 0)
		prompt:SetAttribute("Prop", pr.name)
		prompt:SetAttribute("Def", pr.prop)
		prompt:SetAttribute("Room", pr.room)
		prompt.Parent = p
		p.Parent = folder
	end
	folder.Parent = garage
	return folder
end

local function actionRemote(): RemoteEvent
	local r = ReplicatedStorage:FindFirstChild("GarageAction")
	if r and r:IsA("RemoteEvent") then
		return r
	end
	local e = Instance.new("RemoteEvent")
	e.Name = "GarageAction"
	e.Parent = ReplicatedStorage
	return e
end

-- Built-in: dyno pull. Flashes the console beacon and shakes the hero car on the
-- rollers (if it is shown) for 8 s; sets the
-- DynoRunning attribute on the DynoBay model so your own scripts can add sound/VFX.
local dynoBusy = false
local function dynoPull(_player: Player, info: Info)
	if dynoBusy then
		return
	end
	local garage = info.prompt:FindFirstAncestorWhichIsA("Model")
	if not garage then
		return
	end
	local dyno: Instance? = nil
	local car: Model? = nil
	for _, pr in (Layout :: any).props do
		if pr.prop == "DynoBay" then
			dyno = garage:FindFirstChild(pr.name, true)
		elseif pr.kind == "hero_car" and pr.host and string.find(pr.host, "DynoBay", 1, true) then
			local m = garage:FindFirstChild(pr.name, true)
			car = if m and m:IsA("Model") then m else nil
		end
	end
	local beacon: BasePart? = nil
	if info.model then
		local b = info.model:FindFirstChild(info.prop .. "_Beacon", true) -- imported mesh
		if not b then
			for _, d in info.model:GetDescendants() do -- blockout: Beacon_<n> Parts
				if d:IsA("BasePart") and string.sub(d.Name, 1, 7) == "Beacon_" then
					b = d
					break
				end
			end
		end
		beacon = if b and b:IsA("BasePart") then b else nil
	end
	dynoBusy = true
	info.prompt.Enabled = false
	if dyno then
		dyno:SetAttribute("DynoRunning", true)
	end
	local carCF = if car then car:GetPivot() else nil
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function()
		local t = os.clock() - t0
		if t > 8 then
			conn:Disconnect()
			if car and carCF then
				car:PivotTo(carCF)
			end
			if beacon then
				beacon.Material = Enum.Material.SmoothPlastic
			end
			if dyno then
				dyno:SetAttribute("DynoRunning", false)
			end
			info.prompt.Enabled = true
			dynoBusy = false
			return
		end
		local load = math.clamp(math.min(t, 8 - t) / 2, 0, 1) -- ramp up, hold, spin down
		if car and carCF then
			local j = 0.03 * load
			car:PivotTo(carCF * CFrame.new(0, (math.random() - 0.5) * j, 0) * CFrame.Angles((math.random() - 0.5) * j * 0.2, 0, 0))
		end
		if beacon then
			beacon.Material = if math.floor(t * 4) % 2 == 0 then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
	end)
end
handlers["Run Dyno Pull"] = dynoPull

function GaragePrompts.listen(garage: Model): RBXScriptConnection
	assert(RunService:IsServer(), "GaragePrompts.listen runs on the server")
	local remote = actionRemote()
	local folder = garage:FindFirstChild("Prompts")
	assert(folder, "call GaragePrompts.attach(garage) first")
	local ProximityPromptService = game:GetService("ProximityPromptService")
	return ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if not prompt:IsDescendantOf(garage) then
			return
		end
		local propName = prompt:GetAttribute("Prop")
		if typeof(propName) ~= "string" then
			return
		end
		local info: Info = {
			prop = propName,
			def = prompt:GetAttribute("Def") :: string,
			room = prompt:GetAttribute("Room") :: string,
			action = prompt.ActionText,
			object = prompt.ObjectText,
			model = garage:FindFirstChild(propName, true),
			prompt = prompt,
		}
		local h = handlers[info.action]
		if h then
			task.spawn(h, player, info)
		else
			remote:FireClient(player, info.action, info.prop, info.def)
		end
	end)
end

return GaragePrompts
