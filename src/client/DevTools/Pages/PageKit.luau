--[[
	What every page of the developer panel gets, and the one way they run a command.
]]

local DevClient = require("../DevClient")

export type Page = {
	-- Runs each time the page is shown.
	onShown: (() -> ())?,
}
export type Panel = {
	-- Writes on the line at the bottom of the panel.
	say: (text: string, isProblem: boolean?) -> (),
}

local PageKit = {}

-- Runs a command and says how it went. Returns its answer, or nil when it was refused.
function PageKit.run(panel: Panel, done: string, name: string, argument: { [string]: any }?): any
	panel.say("Working...")
	local result = DevClient.call(name, argument)
	if not result.ok then
		panel.say(DevClient.explain(result.error), true)
		return nil
	end
	panel.say(done)
	return result.value
end

return PageKit
