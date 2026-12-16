--[[
	Keeps playtest reports: always in the server's memory, and in a DataStore when there is one.

	Each report has its own key. A list for each day holds only the short summaries, so the review
	panel can show many reports with a few requests. The DataStore and the waiting are passed in, so
	tests run this without Roblox. Only the server uses it.
]]

local ReportRules = require("./ReportRules")

type Report = ReportRules.Report
type Summary = ReportRules.Summary

-- The part of a DataStore this uses.
export type Backend = {
	GetAsync: (self: any, key: string) -> any,
	UpdateAsync: (self: any, key: string, change: (old: any) -> any) -> any,
}
export type ReportStore = {
	-- Remembers the report on this server. It can be read at once, saved or not.
	add: (report: Report) -> (),
	-- Writes it to the DataStore, trying again after failures. Yields.
	save: (id: string, attempts: number) -> boolean,
	isSaved: (id: string) -> boolean,
	-- Newest first, with whether the saved reports could be read. Yields.
	list: (now: number, days: number) -> ({ Summary }, boolean),
	get: (id: string) -> Report?,
	-- Yields. The second value is false when only this server knows the new status.
	setStatus: (id: string, status: string) -> (boolean, boolean),
}

local SECONDS_PER_DAY = 86400
-- The DataStore allows 4 MB in a key; this many summaries stay far below it.
local MAX_PER_DAY = 2000

local ReportStore = {}

local function reportKey(id: string): string
	return `report_{id}`
end

local function dayKey(day: string): string
	return `day_{day}`
end

function ReportStore.new(
	backend: Backend?,
	kept: number,
	wait: (seconds: number) -> ()
): ReportStore
	local reports: { [string]: Report } = {}
	local order: { string } = {}
	local saved: { [string]: boolean } = {}

	local function try<T>(attempts: number, run: () -> T): (boolean, T?)
		for attempt = 1, attempts do
			local succeeded, result = pcall(run)
			if succeeded then
				return true, result
			end
			if attempt < attempts then
				wait(2 ^ attempt)
			end
		end
		return false, nil
	end

	local function putSummary(summary: Summary, attempts: number): boolean
		local store = backend
		if not store then
			return false
		end
		return (
			try(attempts, function()
				store:UpdateAsync(dayKey(ReportRules.dayOf(summary.time)), function(old)
					local list: { Summary } = if type(old) == "table" then old else {}
					for index, existing in list do
						if existing.id == summary.id then
							list[index] = summary
							return list
						end
					end
					if #list >= MAX_PER_DAY then
						table.remove(list, 1)
					end
					table.insert(list, summary)
					return list
				end)
				return true
			end)
		)
	end

	local function putReport(report: Report, attempts: number): boolean
		local store = backend
		if not store then
			return false
		end
		return (
			try(attempts, function()
				store:UpdateAsync(reportKey(report.summary.id), function()
					return report
				end)
				return true
			end)
		)
	end

	local function get(id: string): Report?
		if reports[id] then
			return reports[id]
		end
		local store = backend
		if not store then
			return nil
		end
		local _, found = try(1, function()
			return store:GetAsync(reportKey(id))
		end)
		return if type(found) == "table" then found :: any else nil
	end

	return {
		add = function(report)
			local id = report.summary.id
			if not reports[id] then
				table.insert(order, id)
			end
			reports[id] = report
			while #order > kept do
				local oldest = table.remove(order, 1) :: string
				reports[oldest] = nil
				saved[oldest] = nil
			end
		end,

		save = function(id, attempts)
			local report = reports[id]
			if not report then
				return false
			end
			-- The list last, so it never names a report that cannot be opened.
			local isSaved = putReport(report, attempts) and putSummary(report.summary, attempts)
			if isSaved and reports[id] then
				saved[id] = true
			end
			return isSaved
		end,

		isSaved = function(id)
			return saved[id] == true
		end,

		list = function(now, days)
			local byId: { [string]: Summary } = {}
			local couldRead = backend ~= nil
			local store = backend
			if store then
				for day = 0, days - 1 do
					local key = dayKey(ReportRules.dayOf(now - day * SECONDS_PER_DAY))
					local succeeded, found = try(1, function()
						return store:GetAsync(key)
					end)
					if not succeeded then
						-- The other days would fail the same way, and each costs a request.
						couldRead = false
						break
					end
					if type(found) == "table" then
						for _, summary in found :: any do
							byId[summary.id] = summary
						end
					end
				end
			end
			for id, report in reports do
				byId[id] = report.summary
			end
			local summaries: { Summary } = {}
			for _, summary in byId do
				table.insert(summaries, summary)
			end
			table.sort(summaries, function(a, b)
				return a.id > b.id
			end)
			return summaries, couldRead
		end,

		get = get,

		setStatus = function(id, status)
			local report = get(id)
			if not report then
				return false, false
			end
			report.summary.status = status
			-- A copy that only lives in memory stays there if the DataStore cannot be reached.
			return true, putReport(report, 2) and putSummary(report.summary, 2)
		end,
	}
end

return ReportStore
