--[[
	Takes a picture when the player asks, and offers to keep it.

	Roblox saves it to the player's own captures after they agree. Game scripts cannot read a picture's
	contents, so it cannot be attached to a report: the report only says that one was taken.
]]

local CaptureService = game:GetService("CaptureService")

export type Outcome = "Saved" | "NotSaved" | "Unsupported"

local TIMEOUT_SECONDS = 60

local Screenshot = {}

-- Yields until the player has answered. `hide` runs before the picture and `show` after it.
function Screenshot.take(hide: () -> (), show: () -> ()): Outcome
	local outcome: Outcome? = nil
	hide()
	-- Lets the window disappear first.
	task.wait(0.15)
	local succeeded = pcall(function()
		CaptureService:TakeScreenshotCaptureAsync(function(result: any, capture: any)
			show()
			if result ~= Enum.ScreenshotCaptureResult.Success or not capture then
				outcome = "Unsupported"
				return
			end
			local asked = pcall(function()
				CaptureService:PromptSaveCapturesToGallery({ capture }, function(results: any)
					local isSaved = false
					if type(results) == "table" then
						for _, saved in results do
							isSaved = isSaved or saved == true
						end
					end
					outcome = if isSaved then "Saved" else "NotSaved"
				end)
			end)
			if not asked then
				outcome = "Unsupported"
			end
		end, { UICaptureMode = Enum.UICaptureMode.All })
	end)
	if not succeeded then
		show()
		return "Unsupported"
	end
	local deadline = os.clock() + TIMEOUT_SECONDS
	while not outcome and os.clock() < deadline do
		task.wait(0.1)
	end
	show()
	return outcome or "NotSaved"
end

return Screenshot
