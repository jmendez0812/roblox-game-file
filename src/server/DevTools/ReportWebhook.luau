--[[
	Sends a short copy of each report to a web address, when EnableExternalFeedbackWebhook is on.

	The address is a secret named in DevToolsConfig.report.webhookSecret. Add it on the Creator
	Dashboard under the experience's Secrets. HttpService hands it over as a sealed value that scripts
	cannot read or print, and it never reaches a client. Without it, reports are still kept and saved.

	The body has the shape Discord, and most tools that copy it, accept. It leaves out the player's id,
	device and logs; those stay in the saved report.
]]

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DevToolsConfig = require(ReplicatedStorage.Shared.Config.DevToolsConfig)
local PlaceRules = require(ReplicatedStorage.Shared.DevTools.PlaceRules)
local ReportRules = require(ReplicatedStorage.Shared.DevTools.ReportRules)
local DevPermissions = require("./DevPermissions")

local ATTEMPTS = 3
local GAP_SECONDS = 2
local MAX_WAITING = 20

local waiting: { ReportRules.Report } = {}
local isSending = false
-- What happened to each report sent from this server.
local deliveries: { [string]: string } = {}

local ReportWebhook = {}

local function body(report: ReportRules.Report): string
	local summary, server = report.summary, report.server
	local lines = {
		`**{summary.id}** · {ReportRules.labelOf(ReportRules.SEVERITIES, summary.severity)} · {ReportRules.labelOf(
			ReportRules.CATEGORIES,
			summary.category
		)}`,
		report.description,
		`{server.place} · \`{PlaceRules.toCommand(server.x, server.y, server.z)}\``,
		`Build {server.gameVersion} (place version {server.placeVersion})`,
	}
	return HttpService:JSONEncode({
		content = string.sub(table.concat(lines, "\n"), 1, 1900),
		-- A report must not be able to notify a whole chat server.
		allowed_mentions = { parse = {} },
	})
end

-- Returns nil once the other side accepted it, or why it did not.
local function send(report: ReportRules.Report): string?
	local found, secret = pcall(function()
		return HttpService:GetSecret(DevToolsConfig.report.webhookSecret)
	end)
	if not found or not secret then
		return "no address is set up"
	end
	local problem = "no answer"
	for attempt = 1, ATTEMPTS do
		local succeeded, response = pcall(function()
			return HttpService:RequestAsync({
				Url = secret :: any,
				Method = "POST",
				Headers = { ["Content-Type"] = "application/json" },
				Body = body(report),
			})
		end)
		if succeeded and response.Success then
			return nil
		end
		-- The engine's message could name the address, so it is not repeated.
		problem = if succeeded then `status {response.StatusCode}` else "the request failed"
		local isRefused = succeeded
			and response.StatusCode >= 400
			and response.StatusCode < 500
			and response.StatusCode ~= 429
		if isRefused or attempt == ATTEMPTS then
			break
		end
		task.wait(GAP_SECONDS * 2 ^ attempt)
	end
	return problem
end

local function sendAll()
	isSending = true
	while #waiting > 0 do
		local report = table.remove(waiting, 1) :: ReportRules.Report
		local succeeded, problem = pcall(send, report)
		if succeeded and not problem then
			deliveries[report.summary.id] = "Sent"
		else
			deliveries[report.summary.id] = `Not sent: {problem}`
			warn(`[Feedback] {report.summary.id} was not sent to the webhook: {problem}`)
		end
		task.wait(GAP_SECONDS)
	end
	isSending = false
end

function ReportWebhook.queue(report: ReportRules.Report)
	if not DevPermissions.isOn("Webhook") then
		return
	end
	if #waiting >= MAX_WAITING then
		deliveries[report.summary.id] = "Not sent: too many reports were waiting"
		return
	end
	deliveries[report.summary.id] = "Waiting"
	table.insert(waiting, report)
	if not isSending then
		task.spawn(sendAll)
	end
end

function ReportWebhook.status(id: string): string
	if not DevPermissions.isOn("Webhook") then
		return "Off"
	end
	return deliveries[id] or "Not sent from this server"
end

return ReportWebhook
