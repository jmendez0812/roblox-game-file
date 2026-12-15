--[[
	Test-only controls for the multiplayer DriveTest place. This script is included only by
	drive-test.project.json, never by the game project.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

if not RunService:IsStudio() then
	return
end

local DrivingService = require(ServerScriptService.Server.Services.DrivingService)
local Vehicles = Workspace:WaitForChild("Vehicles")

type SavedCharacter = { pivot: CFrame, root: BasePart, anchored: boolean }
local savedCharacters: { [Player]: { [Player]: SavedCharacter } } = {}

local function restoreCharacter(requester: Player, target: Player): boolean
	local savedByTarget = savedCharacters[requester]
	local saved = savedByTarget and savedByTarget[target]
	local character = target.Character
	if
		not savedByTarget
		or not saved
		or not character
		or not saved.root:IsDescendantOf(character)
	then
		return false
	end

	saved.root.Anchored = true
	character:PivotTo(saved.pivot)
	saved.root.Anchored = saved.anchored
	savedByTarget[target] = nil
	return true
end

local function getOtherPlayer(requester: Player, userId: unknown): Player?
	if type(userId) ~= "number" or userId % 1 ~= 0 then
		return nil
	end
	local target = Players:GetPlayerByUserId(userId)
	return if target and target ~= requester and target.Character then target else nil
end

local function finite(value: unknown): boolean
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local control = Instance.new("RemoteFunction")
control.Name = "DriveTestControl"
control.OnServerInvoke = function(
	requester: Player,
	action: unknown,
	targetUserId: unknown,
	x: unknown,
	y: unknown,
	z: unknown,
	facingX: unknown,
	facingZ: unknown
): any
	if not RunService:IsStudio() or requester.Parent ~= Players then
		return false
	end

	local target = getOtherPlayer(requester, targetUserId)
	if action == "PlaceOtherPlayer" then
		if
			not target
			or not finite(x)
			or not finite(y)
			or not finite(z)
			or not finite(facingX)
			or not finite(facingZ)
			or math.abs(x :: number) > 5000
			or math.abs(y :: number) > 500
			or math.abs(z :: number) > 5000
			or Vector2.new(facingX :: number, facingZ :: number).Magnitude < 0.2
		then
			return false
		end
		local character = target.Character :: Model
		local root = character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			return false
		end

		local savedByTarget = savedCharacters[requester]
		if not savedByTarget then
			savedByTarget = {}
			savedCharacters[requester] = savedByTarget
		end
		if not savedByTarget[target] then
			savedByTarget[target] = {
				pivot = character:GetPivot(),
				root = root,
				anchored = root.Anchored,
			}
		end
		root.Anchored = true
		character:PivotTo(
			CFrame.lookAlong(
				Vector3.new(x :: number, y :: number, z :: number),
				Vector3.new(facingX :: number, 0, facingZ :: number).Unit
			)
		)
		return true
	elseif action == "RestoreOtherPlayer" then
		return target ~= nil and restoreCharacter(requester, target)
	elseif action == "ResetOwnCarWithBlockedPoint" then
		if not target then
			return { ok = false, error = "NeedOtherPlayer" }
		end
		local character = target.Character :: Model
		local targetRoot = character:FindFirstChild("HumanoidRootPart")
		local point = Workspace.TestTrack.ResetPoints:GetChildren()[1]
		local vehicle: Model? = nil
		for _, candidate in Vehicles:GetChildren() do
			if
				candidate:IsA("Model")
				and candidate:GetAttribute("OwnerUserId") == requester.UserId
			then
				vehicle = candidate
				break
			end
		end
		if
			not targetRoot
			or not targetRoot:IsA("BasePart")
			or not point
			or not point:IsA("BasePart")
			or not vehicle
			or not vehicle.PrimaryPart
		then
			return { ok = false, error = "TestSetupFailed" }
		end

		local savedByTarget = savedCharacters[requester]
		if not savedByTarget then
			savedByTarget = {}
			savedCharacters[requester] = savedByTarget
		end
		if not savedByTarget[target] then
			savedByTarget[target] = {
				pivot = character:GetPivot(),
				root = targetRoot,
				anchored = targetRoot.Anchored,
			}
		end
		targetRoot.Anchored = true
		character:PivotTo(point.CFrame * CFrame.new(0, 3.2, 0))
		vehicle:PivotTo(CFrame.new(3000, vehicle:GetPivot().Position.Y, 0))
		local result = DrivingService.reset(requester)
		local position = vehicle:GetPivot().Position
		local clearOfBlocker = (position - point.Position).Magnitude > 3
		return {
			ok = result.ok,
			error = result.error,
			clearOfBlocker = clearOfBlocker,
			x = position.X,
			y = position.Y,
			z = position.Z,
			blockedX = point.Position.X,
			blockedY = point.Position.Y,
			blockedZ = point.Position.Z,
		}
	end
	return false
end
control.Parent = ReplicatedStorage

Players.PlayerRemoving:Connect(function(player)
	local savedByTarget = savedCharacters[player]
	if savedByTarget then
		for target in savedByTarget do
			restoreCharacter(player, target)
		end
		savedCharacters[player] = nil
	end
	for requester, entries in savedCharacters do
		entries[player] = nil
		if next(entries) == nil then
			savedCharacters[requester] = nil
		end
	end
end)
