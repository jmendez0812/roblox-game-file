--[[
	Lists playtest reports, shows one in full, and takes the developer to where it happened.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlaceRules = require(ReplicatedStorage.Shared.DevTools.PlaceRules)
local ReportRules = require(ReplicatedStorage.Shared.DevTools.ReportRules)
local VehicleConfig = require(ReplicatedStorage.Shared.Config.VehicleConfig)
local Elements = require("../../UI/Elements")
local PageKit = require("./PageKit")
local ToolkitUi = require("../ToolkitUi")

-- Not a real choice, so the server ignores it and every report matches.
local ANY = "Any"
-- The recorder keeps eight moments a second, which is more than anyone reads.
local MOMENTS_PER_LINE = 4
local MOMENT = "-%.1fs at %.0f %.0f %.0f, speed %.0f, wheels %d, gas %.1f, brake %.1f, steer %.1f,"
	.. " %.0f fps"

local ReportsPage = {}

local function withAny(list: { ReportRules.Choice }, label: string): { ReportRules.Choice }
	return table.move(list, 1, #list, 2, { { id = ANY, label = label } })
end

local function describeDriving(samples: { ReportRules.Sample }): string
	local lines: { string } = {}
	for index, sample in samples do
		if index % MOMENTS_PER_LINE == 1 or index == #samples then
			table.insert(lines, string.format(MOMENT, table.unpack(sample)))
		end
	end
	return if #lines > 0 then table.concat(lines, "\n") else "Nothing was recorded."
end

-- Every plain field, one per line.
local function describe(values: any): string
	local lines: { string } = {}
	for name, value in values do
		if type(value) ~= "table" then
			table.insert(lines, `{name}: {value}`)
		end
	end
	table.sort(lines)
	return table.concat(lines, "\n")
end

local function describeLog(lines: { string }): string
	return if #lines > 0 then table.concat(lines, "\n") else "No warnings or errors."
end

local function showReport(parent: Instance, panel: PageKit.Panel, found: any, goBack: () -> ())
	local report: ReportRules.Report = found.report
	local summary, server, client = report.summary, report.server, report.client
	ToolkitUi.clear(parent)
	ToolkitUi.action(ToolkitUi.flow(parent), "Back to the list", goBack)

	local category = ReportRules.labelOf(ReportRules.CATEGORIES, summary.category)
	local severity = ReportRules.labelOf(ReportRules.SEVERITIES, summary.severity)
	ToolkitUi.heading(parent, `{category}, {severity}`)
	ToolkitUi.copyable(parent, summary.id)
	ToolkitUi.text(parent, report.description, Elements.Colors.text)
	if report.details ~= "" then
		ToolkitUi.text(parent, report.details, Elements.Colors.text)
	end
	ToolkitUi.text(
		parent,
		`From {summary.userName} ({summary.userId}), {os.date("!%Y-%m-%d %H:%M", summary.time)} UTC.`
			.. ` Webhook: {found.webhook}.`
	)

	ToolkitUi.heading(parent, "Status")
	ToolkitUi.choices(parent, ReportRules.STATUSES, summary.status, function(status)
		local argument = { id = summary.id, status = status }
		local answer = PageKit.run(panel, `Marked as {status}.`, "setReportStatus", argument)
		if answer and not answer.isSaved then
			panel.say(`Marked as {status} on this server only: it could not be saved.`, true)
		end
	end)

	ToolkitUi.heading(parent, `Where: {server.place}`)
	ToolkitUi.copyable(parent, PlaceRules.toCommand(server.x, server.y, server.z))
	local row = ToolkitUi.flow(parent)
	ToolkitUi.action(row, "Go there", function()
		local target = { x = server.x, y = server.y, z = server.z, yaw = server.yaw }
		PageKit.run(panel, "You are where it was reported.", "teleport", target)
	end)
	local vehicle = server.vehicle
	if vehicle then
		local definition = VehicleConfig[vehicle.id]
		local name = if definition then definition.displayName else vehicle.id
		ToolkitUi.action(row, `Put a {name} there`, function()
			if not PageKit.run(panel, "Spawned.", "spawnCar", { vehicle = vehicle.id }) then
				return
			end
			PageKit.run(panel, "The same car, in the same spot.", "teleport", {
				x = vehicle.x,
				y = vehicle.y,
				z = vehicle.z,
				yaw = vehicle.yaw,
				withCar = true,
			})
		end)
		ToolkitUi.heading(parent, "Their car, as the server saw it")
		ToolkitUi.text(parent, describe(vehicle))
	end

	ToolkitUi.heading(parent, "Server")
	ToolkitUi.text(parent, describe(server))
	ToolkitUi.text(parent, `Nearby: {table.concat(server.nearby, ", ")}`)
	ToolkitUi.heading(parent, "Their device, as it reported itself")
	ToolkitUi.text(parent, `{describe(client.words)}\n{describe(client.numbers)}`)
	ToolkitUi.heading(parent, "The seconds before")
	ToolkitUi.text(parent, describeDriving(client.samples))
	ToolkitUi.heading(parent, "Server log")
	ToolkitUi.text(parent, describeLog(server.logs))
	ToolkitUi.heading(parent, "Their log")
	ToolkitUi.text(parent, describeLog(client.logs))
end

function ReportsPage.build(page: Instance, panel: PageKit.Panel): PageKit.Page
	local filters = ToolkitUi.group(page)
	local content = ToolkitUi.group(page)
	local search =
		ToolkitUi.input(filters, "Search by number, player or words", ToolkitUi.ROW_HEIGHT)
	local category, severity, status: ToolkitUi.Choices
	local showList: () -> ()

	local function addSummary(summary: ReportRules.Summary)
		local severityName = ReportRules.labelOf(ReportRules.SEVERITIES, summary.severity)
		local button = Elements.button({
			Name = summary.id,
			LayoutOrder = #content:GetChildren() + 1,
			Size = UDim2.new(1, 0, 0, 58),
			Text = `{summary.title}\n{severityName}, {summary.status}, {summary.place}, {summary.userName}`,
			TextSize = 15,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = content,
		}, function()
			local found = PageKit.run(panel, `Opened {summary.id}.`, "report", { id = summary.id })
			if found then
				filters.Visible = false
				showReport(content, panel, found, showList)
			end
		end)
		Elements.create("UIPadding", { PaddingLeft = UDim.new(0, 12), Parent = button })
	end

	function showList()
		filters.Visible = true
		local found = PageKit.run(panel, "Loaded.", "reports", {
			category = category.get(),
			severity = severity.get(),
			status = status.get(),
			search = search.Text,
		})
		if not found then
			return
		end
		ToolkitUi.clear(content)
		if not found.hasSaved then
			ToolkitUi.text(
				content,
				"Saved reports could not be read, so these are only the ones this server received."
					.. " In Studio, saving needs a published place with API access turned on.",
				Elements.Colors.danger
			)
		end
		ToolkitUi.text(content, `{#found.reports} shown of {found.total}.`)
		for _, summary in found.reports do
			addSummary(summary)
		end
	end

	local function refresh()
		showList()
	end
	category =
		ToolkitUi.choices(filters, withAny(ReportRules.CATEGORIES, "All topics"), ANY, refresh)
	severity =
		ToolkitUi.choices(filters, withAny(ReportRules.SEVERITIES, "Any severity"), ANY, refresh)
	status =
		ToolkitUi.choices(filters, withAny(ReportRules.STATUSES, "Any status"), "Open", refresh)
	search.FocusLost:Connect(function(wasEnter)
		if wasEnter then
			showList()
		end
	end)
	ToolkitUi.action(ToolkitUi.flow(filters), "Refresh", refresh)

	return {
		onShown = function()
			-- Keeps an open report open.
			if filters.Visible then
				showList()
			end
		end,
	}
end

return ReportsPage
