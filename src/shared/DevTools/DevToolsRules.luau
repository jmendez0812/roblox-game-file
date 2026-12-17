--[[
	What the switches in DevToolsConfig add up to, and who counts as a developer. The server decides
	with this; a client only uses it to know what to show.
]]

export type Feature = "Toolkit" | "Overlay" | "Tests" | "Feedback" | "Webhook"
export type Switches = {
	EnableDevToolkit: boolean,
	EnableDevOverlay: boolean,
	EnablePlaytestFeedback: boolean,
	EnableAutomatedTestTools: boolean,
	EnableExternalFeedbackWebhook: boolean,
}
export type DeveloperList = {
	userIds: { number },
	includesOwner: boolean,
	includesStudio: boolean,
}

local DevToolsRules = {}

-- Only `true` turns something on, so a missing or misspelled switch is off.
function DevToolsRules.isOn(switches: Switches, feature: Feature): boolean
	local toolkit = switches.EnableDevToolkit == true
	if feature == "Toolkit" then
		return toolkit
	elseif feature == "Overlay" then
		return toolkit and switches.EnableDevOverlay == true
	elseif feature == "Tests" then
		return toolkit and switches.EnableAutomatedTestTools == true
	elseif feature == "Feedback" then
		return switches.EnablePlaytestFeedback == true
	elseif feature == "Webhook" then
		return switches.EnablePlaytestFeedback == true
			and switches.EnableExternalFeedbackWebhook == true
	end
	return false
end

-- `ownerId` is nil when a group owns the experience; list its developers by id.
function DevToolsRules.isDeveloper(
	switches: Switches,
	list: DeveloperList,
	userId: number,
	ownerId: number?,
	isStudio: boolean
): boolean
	if not DevToolsRules.isOn(switches, "Toolkit") then
		return false
	end
	if list.includesStudio == true and isStudio then
		return true
	end
	if list.includesOwner == true and ownerId ~= nil and ownerId > 0 and userId == ownerId then
		return true
	end
	return table.find(list.userIds, userId) ~= nil
end

function DevToolsRules.validateList(list: DeveloperList): { string }
	local problems: { string } = {}
	for index, userId in list.userIds :: { unknown } do
		if type(userId) ~= "number" or userId % 1 ~= 0 or userId < 1 then
			table.insert(problems, `userIds[{index}] must be a UserId, not a name`)
		end
	end
	return problems
end

return DevToolsRules
