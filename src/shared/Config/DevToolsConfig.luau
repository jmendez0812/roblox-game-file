--[[
	Switches and limits for the developer toolkit and for playtest feedback. Guide:
	docs/DEVELOPER_TOOLKIT.md.

	Clients can read this file, so it must never hold a secret or a list of developers. Who counts as
	a developer is in src/server/DevTools/DevUserIds.luau. DevToolsRules decides what a switch means:
	EnableDevToolkit overrides every developer switch, and feedback works without it.
]]

export type Tunable = {
	key: string,
	label: string,
	min: number,
	max: number,
	-- True for a setting the whole server shares. The others change one car.
	isShared: boolean,
}

local tunables: { Tunable } = {
	{ key = "gravity", label = "Gravity (everyone here)", min = 0.25, max = 2, isShared = true },
	{ key = "climbAssist", label = "Climb assist", min = 0, max = 1.25, isShared = false },
	{ key = "topSpeed", label = "Top speed", min = 0.5, max = 1.5, isShared = false },
	{ key = "acceleration", label = "Acceleration", min = 0.5, max = 2, isShared = false },
	{ key = "brakes", label = "Brake force", min = 0.5, max = 2, isShared = false },
	{ key = "grip", label = "Tire grip", min = 0.5, max = 1.5, isShared = false },
	{ key = "stiffness", label = "Suspension stiffness", min = 0.5, max = 1.4, isShared = false },
	{ key = "damping", label = "Suspension damping", min = 0.5, max = 1.5, isShared = false },
	{ key = "steering", label = "Steering lock", min = 0.6, max = 1.5, isShared = false },
}

local DevToolsConfig = {
	-- The F4 panel and every developer command. While off, the server refuses them all.
	EnableDevToolkit = true,
	-- The diagnostic overlay and the visualizers, which only developers can open.
	EnableDevOverlay = true,
	-- The F6 bug reporter, for every player. It does not need the toolkit.
	EnablePlaytestFeedback = true,
	-- The tests in the panel's Tests tab.
	EnableAutomatedTestTools = true,
	-- Also sends each report to the web address in the experience's "PlaytestReportWebhook" secret.
	EnableExternalFeedbackWebhook = false,

	-- The last seconds of driving that go with a report. Kept on the player's device until then.
	recorder = { seconds = 10, samplesPerSecond = 8 },

	report = {
		minDescription = 5,
		maxDescription = 800,
		maxDetails = 800,
		maxLogLines = 15,
		maxLogLength = 240,
		-- How far around the player to name objects, and how many.
		nearbyRadius = 12,
		maxNearby = 6,
		-- Reports each server remembers, saved or not.
		keptOnServer = 100,
		-- How many days of saved reports the review list loads.
		reviewDays = 14,
		saveAttempts = 4,
		webhookSecret = "PlaytestReportWebhook",
	},

	-- Each value multiplies the normal one, which is 1. Nothing here changes HandlingConfig.
	tunables = tunables,
}

return DevToolsConfig
