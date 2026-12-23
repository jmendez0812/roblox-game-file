-- A restrained angle-dependent tint. Save data and shared paint attributes
-- always retain the exact swatch. Include preview bumpers and newly fitted panels.
local function coat(model: Model)
	local panels: { [BasePart]: boolean } = {}
	local function add(item: Instance)
		if item:IsA("BasePart") and item:HasTag("Paintable") then
			panels[item] = false
		end
	end
	for _, item in model:GetDescendants() do
		add(item)
	end
	local added = model.DescendantAdded:Connect(add)
	local removed = model.DescendantRemoving:Connect(function(item)
		if item:IsA("BasePart") then
			panels[item] = nil
		end
	end)
	local function update(camera: Camera?)
		local angle = 0
		if camera then
			local eye = model:GetPivot():PointToObjectSpace(camera.CFrame.Position)
			angle = math.abs(eye.X) / math.max(eye.Magnitude, 0.1)
		end
		for panel, tinted in panels do
			local pearl = camera ~= nil and panel:GetAttribute("Pearl") == true
			if not pearl and not tinted then
				continue
			end
			local base = panel:GetAttribute("CoatBase")
			if typeof(base) ~= "Color3" then
				continue
			end
			local color = base
			if pearl then
				local h, s, b = base:ToHSV()
				local highlight = Color3.fromHSV((h + 0.095) % 1, s * 0.79, math.min(1, b + 0.19))
				if s < 0.09 then
					highlight = Color3.fromRGB(183, 208, 248)
				end
				color = base:Lerp(highlight, angle * angle * (if s < 0.09 then 0.16 else 0.43))
			end
			if panel.Color ~= color then
				panel.Color = color
			end
			panels[panel] = pearl
		end
	end
	return {
		update = update,
		destroy = function()
			added:Disconnect()
			removed:Disconnect()
			update(nil)
		end,
	}
end
return coat
