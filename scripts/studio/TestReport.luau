--[[
	Turns what the Studio tests printed into results and a readable report. It uses no Lune libraries,
	so tests/ScriptTests can check it.

	A test that was planned but never finished is NOT TESTED, never a pass.
]]

export type Entry = {
	id: string,
	group: string,
	name: string,
	status: string,
	seconds: number,
	detail: string,
	session: string,
}
export type State = {
	entries: { Entry },
	byId: { [string]: Entry },
	problems: { string },
	session: string,
	-- The test running now, and whether every session is over.
	current: string?,
	isDone: boolean,
	-- Waiting for Studio to run at full speed. Nothing is tested meanwhile.
	isSlow: boolean,
}

local LABELS: { [string]: string } = {
	Passed = "PASS",
	Failed = "FAIL",
	Skipped = "SKIPPED",
	NotTested = "NOT TESTED",
}
local ORDER = { "Failed", "NotTested", "Skipped", "Passed" }

local TestReport = {}

function TestReport.new(): State
	return {
		entries = {},
		byId = {},
		problems = {},
		session = "",
		current = nil,
		isDone = false,
		isSlow = false,
	}
end

function TestReport.label(status: string): string
	return LABELS[status] or "NOT TESTED"
end

function TestReport.add(state: State, message: any)
	if message.kind == "session" then
		state.session = message.name
	elseif message.kind == "plan" then
		for _, id in message.tests do
			local entry: Entry = {
				id = id,
				group = "Unfinished",
				name = id,
				status = "NotTested",
				seconds = 0,
				detail = "It did not start",
				session = state.session,
			}
			state.byId[id] = entry
			table.insert(state.entries, entry)
		end
	elseif message.kind == "begin" then
		state.current = message.id
		local entry = state.byId[message.id]
		if entry then
			entry.detail = "It started and never finished"
		end
	elseif message.kind == "result" then
		state.current = nil
		local entry = state.byId[message.id]
		if entry then
			entry.group, entry.name = message.group, message.name
			entry.status, entry.detail = message.status, message.detail
			entry.seconds = message.seconds
		end
	elseif message.kind == "slow" then
		state.current, state.isSlow = nil, true
	elseif message.kind == "quick" then
		state.isSlow = false
	elseif message.kind == "problem" then
		table.insert(state.problems, `{state.session}: {message.text}`)
	elseif message.kind == "end" then
		state.isDone = true
	end
end

function TestReport.count(state: State): { [string]: number }
	local counts = { Passed = 0, Failed = 0, Skipped = 0, NotTested = 0 }
	for _, entry in state.entries do
		local status = if LABELS[entry.status] then entry.status else "NotTested"
		counts[status] += 1
	end
	return counts
end

-- Only a run where every planned test passed or was skipped for a stated reason is good.
function TestReport.isGood(state: State): boolean
	local counts = TestReport.count(state)
	return #state.problems == 0
		and counts.Failed == 0
		and counts.NotTested == 0
		and counts.Passed > 0
end

function TestReport.summary(state: State): string
	local counts = TestReport.count(state)
	return `{counts.Passed} PASS, {counts.Failed} FAIL, {counts.Skipped} SKIPPED, `
		.. `{counts.NotTested} NOT TESTED`
end

local function cell(text: string): string
	return (string.gsub(string.gsub(text, "|", "/"), "%s+", " "))
end

function TestReport.markdown(state: State, header: { string }): string
	local lines = { "# Studio test report", "" }
	for _, line in header do
		table.insert(lines, `- {line}`)
	end
	table.insert(lines, `- Result: **{TestReport.summary(state)}**`)
	for _, problem in state.problems do
		table.insert(lines, `- Problem: {cell(problem)}`)
	end
	for _, status in ORDER do
		local rows = {}
		for _, entry in state.entries do
			if entry.status == status then
				table.insert(
					rows,
					string.format(
						"| `%s` | %s | %.1f | %s |",
						entry.id,
						cell(entry.name),
						entry.seconds,
						cell(entry.detail)
					)
				)
			end
		end
		if #rows > 0 then
			table.insert(lines, `\n## {TestReport.label(status)} ({#rows})\n`)
			table.insert(lines, "| Test | What it checks | Seconds | Detail |")
			table.insert(lines, "| --- | --- | --- | --- |")
			table.move(rows, 1, #rows, #lines + 1, lines)
		end
	end
	return table.concat(lines, "\n") .. "\n"
end

return TestReport
