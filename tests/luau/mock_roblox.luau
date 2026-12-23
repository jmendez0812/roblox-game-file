--[[
	Minimal Roblox API mock for running the garage modules under the stand-alone
	Luau VM (tests/test_luau_runtime.py). Covers only what roblox/src/** uses:
	Vector3, CFrame, Color3, UDim/UDim2, Font, Enum, Instance (tree, attributes,
	Clone, GetPivot/PivotTo), game:GetService, workspace, OverlapParams.
	Not a simulator: no physics, rendering or events beyond stubs.
]]

local M = {}

---------------------------------------------------------------- Vector3
local V = {}
V.__index = function(v, k)
	if k == "Magnitude" then
		return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
	elseif k == "Unit" then
		local m = math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
		return M.Vector3.new(v.X / m, v.Y / m, v.Z / m)
	end
	return V[k]
end
local function vec(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0, __vec = true }, V)
end
V.__add = function(a, b)
	return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
V.__sub = function(a, b)
	return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
V.__unm = function(a)
	return vec(-a.X, -a.Y, -a.Z)
end
V.__mul = function(a, b)
	if type(a) == "number" then
		return vec(b.X * a, b.Y * a, b.Z * a)
	elseif type(b) == "number" then
		return vec(a.X * b, a.Y * b, a.Z * b)
	end
	return vec(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V.__div = function(a, b)
	return vec(a.X / b, a.Y / b, a.Z / b)
end
V.__eq = function(a, b)
	return a.X == b.X and a.Y == b.Y and a.Z == b.Z
end
V.__tostring = function(a)
	return string.format("%g, %g, %g", a.X, a.Y, a.Z)
end
function V.Dot(a, b)
	return a.X * b.X + a.Y * b.Y + a.Z * b.Z
end
function V.Cross(a, b)
	return vec(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X)
end
M.Vector3 = {
	new = vec,
	zero = vec(0, 0, 0),
	one = vec(1, 1, 1),
	xAxis = vec(1, 0, 0),
	yAxis = vec(0, 1, 0),
	zAxis = vec(0, 0, 1),
}

---------------------------------------------------------------- CFrame
-- p = position, r/u/b = columns (RightVector, UpVector, -LookVector)
local C = {}
local function cf(p, r, u, b)
	return setmetatable({ p = p, r = r, u = u, b = b, __cf = true }, C)
end
local function rot(c, v)
	return c.r * v.X + c.u * v.Y + c.b * v.Z
end
C.__index = function(c, k)
	if k == "Position" then
		return c.p
	elseif k == "X" then
		return c.p.X
	elseif k == "Y" then
		return c.p.Y
	elseif k == "Z" then
		return c.p.Z
	elseif k == "LookVector" then
		return -c.b
	elseif k == "UpVector" then
		return c.u
	elseif k == "RightVector" then
		return c.r
	elseif k == "Rotation" then
		return cf(vec(0, 0, 0), c.r, c.u, c.b)
	end
	return C[k]
end
C.__mul = function(a, b)
	if getmetatable(b) == C then
		return cf(a.p + rot(a, b.p), rot(a, b.r), rot(a, b.u), rot(a, b.b))
	end
	return a.p + rot(a, b) -- point
end
C.__add = function(a, v)
	return cf(a.p + v, a.r, a.u, a.b)
end
C.__sub = function(a, v)
	return cf(a.p - v, a.r, a.u, a.b)
end
function C.Inverse(c)
	-- transpose of the rotation
	local r = vec(c.r.X, c.u.X, c.b.X)
	local u = vec(c.r.Y, c.u.Y, c.b.Y)
	local b = vec(c.r.Z, c.u.Z, c.b.Z)
	local inv = cf(vec(0, 0, 0), r, u, b)
	return cf(-(rot(inv, c.p)), r, u, b)
end
function C.ToObjectSpace(a, b)
	return a:Inverse() * b
end
function C.ToWorldSpace(a, b)
	return a * b
end
function C.PointToWorldSpace(a, v)
	return a * v
end
function C.PointToObjectSpace(a, v)
	return a:Inverse() * v
end
function C.VectorToWorldSpace(a, v)
	return rot(a, v)
end
function C.VectorToObjectSpace(a, v)
	return vec(a.r:Dot(v), a.u:Dot(v), a.b:Dot(v))
end
local I = cf(vec(0, 0, 0), vec(1, 0, 0), vec(0, 1, 0), vec(0, 0, 1))
M.CFrame = {
	identity = I,
	new = function(x, y, z)
		if type(x) == "table" then
			return cf(x, I.r, I.u, I.b)
		end
		return cf(vec(x or 0, y or 0, z or 0), I.r, I.u, I.b)
	end,
	fromMatrix = function(p, r, u, b)
		b = b or r:Cross(u)
		return cf(p, r, u, b)
	end,
	lookAt = function(p, target, up)
		up = up or vec(0, 1, 0)
		local look = (target - p).Unit
		local right = look:Cross(up)
		if right.Magnitude < 1e-6 then
			right = look:Cross(vec(0, 0, 1))
		end
		right = right.Unit
		local u = right:Cross(look).Unit
		return cf(p, right, u, -look)
	end,
	Angles = function(rx, ry, rz)
		local function rX(a)
			return cf(vec(0, 0, 0), vec(1, 0, 0), vec(0, math.cos(a), math.sin(a)), vec(0, -math.sin(a), math.cos(a)))
		end
		local function rY(a)
			return cf(vec(0, 0, 0), vec(math.cos(a), 0, -math.sin(a)), vec(0, 1, 0), vec(math.sin(a), 0, math.cos(a)))
		end
		local function rZ(a)
			return cf(vec(0, 0, 0), vec(math.cos(a), math.sin(a), 0), vec(-math.sin(a), math.cos(a), 0), vec(0, 0, 1))
		end
		return rX(rx) * rY(ry) * rZ(rz)
	end,
}

---------------------------------------------------------------- small value types
-- Roblox colors compare by channel values, including across constructors.
local colorMeta = {
	__eq = function(a, b)
		return a.R == b.R and a.G == b.G and a.B == b.B
	end,
}
M.Color3 = {
	fromRGB = function(r, g, b)
		return setmetatable({ R = r / 255, G = g / 255, B = b / 255 }, colorMeta)
	end,
	new = function(r, g, b)
		return setmetatable({ R = r, G = g, B = b }, colorMeta)
	end,
}
M.UDim = {
	new = function(s, o)
		return { Scale = s, Offset = o }
	end,
}
M.Vector2 = {
	new = function(x, y)
		return { X = x or 0, Y = y or 0 }
	end,
}
M.UDim2 = {
	new = function(xs, xo, ys, yo)
		return { X = { Scale = xs, Offset = xo }, Y = { Scale = ys, Offset = yo } }
	end,
	fromScale = function(x, y)
		return { X = { Scale = x, Offset = 0 }, Y = { Scale = y, Offset = 0 } }
	end,
	fromOffset = function(x, y)
		return { X = { Scale = 0, Offset = x }, Y = { Scale = 0, Offset = y } }
	end,
}
M.Font = {
	fromEnum = function(e)
		return { Family = tostring(e) }
	end,
}
M.TweenInfo = { new = function(...)
	return { ... }
end }
M.OverlapParams = { new = function()
	return {}
end }

-- Enum.<Type>.<Item> -> "Enum.<Type>.<Item>" (unknown items exist too: tests don't
-- validate enum names, Studio does)
M.Enum = setmetatable({}, {
	__index = function(_, t)
		return setmetatable({}, {
			__index = function(_, item)
				return "Enum." .. t .. "." .. item
			end,
		})
	end,
})

---------------------------------------------------------------- Instances
local BASEPARTS = { Part = true, WedgePart = true, MeshPart = true }
local SERVICES = {}

local Inst = {}
local function newInstance(className)
	local o = {
		__props = { ClassName = className, Name = className },
		__children = {},
		__attrs = {},
	}
	if BASEPARTS[className] then
		local p = o.__props
		p.CFrame = I
		p.Size = vec(4, 1, 2)
		p.Transparency = 0
		p.CanCollide = true
		p.CanQuery = true
		p.CanTouch = true
		p.CastShadow = true
		p.Anchored = false
		p.MaterialVariant = ""
		p.Material = "Enum.Material.Plastic"
	elseif className == "Model" then
		o.__props.WorldPivot = I
	elseif className == "ProximityPrompt" then
		o.__props.Enabled = true
	end
	return setmetatable(o, Inst)
end
Inst.__index = function(o, k)
	local m = Inst[k]
	if m ~= nil then
		return m
	end
	if k == "Position" and o.__props.CFrame then
		return o.__props.CFrame.p
	end
	local v = o.__props[k]
	if v ~= nil then
		return v
	end
	if k == "Parent" then
		return nil
	end
	local c = o:FindFirstChild(k)
	if c then
		return c
	end
	return nil
end
Inst.__newindex = function(o, k, v)
	if k == "Parent" then
		local old = o.__props.Parent
		if old then
			for i, c in old.__children do
				if c == o then
					table.remove(old.__children, i)
					break
				end
			end
		end
		o.__props.Parent = v
		if v then
			table.insert(v.__children, o)
		end
		return
	end
	if k == "CollisionFidelity" and M.fidelityLocked then
		error("The current thread cannot write 'CollisionFidelity' (lacking capability Plugin)")
	end
	o.__props[k] = v
end
Inst.__tostring = function(o)
	return o.__props.Name
end
function Inst.IsA(o, cls)
	local c = o.__props.ClassName
	if c == cls or cls == "Instance" then
		return true
	end
	if cls == "BasePart" then
		return BASEPARTS[c] == true
	end
	if cls == "PVInstance" then
		return BASEPARTS[c] == true or c == "Model"
	end
	return false
end
function Inst.GetChildren(o)
	return table.clone(o.__children)
end
function Inst.GetDescendants(o)
	local out = {}
	local function walk(x)
		for _, c in x.__children do
			table.insert(out, c)
			walk(c)
		end
	end
	walk(o)
	return out
end
function Inst.FindFirstChild(o, name, recursive)
	for _, c in o.__children do
		if c.__props.Name == name then
			return c
		end
	end
	if recursive then
		for _, c in o.__children do
			local f = c:FindFirstChild(name, true)
			if f then
				return f
			end
		end
	end
	return nil
end
function Inst.WaitForChild(o, name)
	return assert(o:FindFirstChild(name), "WaitForChild: " .. name)
end
function Inst.FindFirstAncestorWhichIsA(o, cls)
	local p = o.__props.Parent
	while p do
		if p:IsA(cls) then
			return p
		end
		p = p.__props.Parent
	end
	return nil
end
function Inst.IsDescendantOf(o, a)
	local p = o.__props.Parent
	while p do
		if p == a then
			return true
		end
		p = p.__props.Parent
	end
	return false
end
function Inst.GetFullName(o)
	local parts = {}
	local x = o
	while x do
		table.insert(parts, 1, x.__props.Name)
		x = x.__props.Parent
	end
	return table.concat(parts, ".")
end
function Inst.SetAttribute(o, k, v)
	assert(type(k) == "string" and not string.find(k, "[^%w_]"), "bad attribute name " .. tostring(k))
	local t = type(v)
	assert(v == nil or t == "string" or t == "number" or t == "boolean", "bad attribute value for " .. k)
	o.__attrs[k] = v
end
function Inst.GetAttribute(o, k)
	return o.__attrs[k]
end
function Inst.Destroy(o)
	o.Parent = nil
end
function Inst.Clone(o)
	local c = newInstance(o.__props.ClassName)
	for k, v in o.__props do
		if k ~= "Parent" then
			c.__props[k] = v
		end
	end
	for k, v in o.__attrs do
		c.__attrs[k] = v
	end
	for _, ch in o.__children do
		ch:Clone().Parent = c
	end
	return c
end
function Inst.GetPivot(o)
	if o.__props.ClassName == "Model" then
		return o.__props.WorldPivot
	end
	return o.__props.CFrame
end
function Inst.PivotTo(o, target)
	if o.__props.ClassName == "Model" then
		local delta = target * o.__props.WorldPivot:Inverse()
		for _, d in o:GetDescendants() do
			if BASEPARTS[d.__props.ClassName] then
				d.__props.CFrame = delta * d.__props.CFrame
			elseif d.__props.ClassName == "Model" then
				d.__props.WorldPivot = delta * d.__props.WorldPivot
			end
		end
		o.__props.WorldPivot = target
	else
		o.__props.CFrame = target
	end
end
function Inst.GetBoundingBox(o)
	return o:GetPivot(), vec(6.5, 5, 16)
end
function Inst.GetExtentsSize(_o)
	return vec(1, 1, 1)
end

M.Instance = {
	new = function(className, parent)
		local o = newInstance(className)
		if parent then
			o.Parent = parent
		end
		return o
	end,
}

local signal = { Connect = function()
	return { Disconnect = function() end }
end, Once = function() end }

local function service(name)
	local s = SERVICES[name]
	if not s then
		s = newInstance(name)
		s.__props.Name = name
		SERVICES[name] = s
	end
	return s
end
service("RunService").__props.Heartbeat = signal
service("ProximityPromptService").__props.PromptTriggered = signal
M.workspace = service("Workspace")
M.workspace.__props.GetPartBoundsInBox = nil
function Inst.GetPartBoundsInBox(_o)
	return {}
end
function Inst.IsServer(_o)
	return true
end
M.game = {
	GetService = function(_, name)
		return service(name)
	end,
}
M.services = SERVICES
M.fidelityLocked = false

return M
