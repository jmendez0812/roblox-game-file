--[[
	Runs one test and says what happened. The developer panel and the Studio test suite share it.

	A test passes only if it checked something and every check held. Finishing without an error is not
	enough: a test that checked nothing is reported as NotTested.
]]

export type Status = "Passed" | "Failed" | "Skipped" | "NotTested"
export type Check = { isOk: boolean, text: string }
export type Context = {
	-- Records one thing that must be true. A failed check does not stop the test.
	check: (isOk: boolean, text: string) -> boolean,
	-- Records a check that everything after it depends on, and stops the test if it fails.
	need: (isOk: boolean, text: string) -> (),
	-- Stops the test without a verdict.
	skip: (reason: string) -> (),
	-- Adds a measurement to the result without judging it.
	note: (text: string) -> (),
}
export type Result = {
	id: string,
	status: Status,
	detail: string, -- why it did not pass, or what it measured
	seconds: number,
	checks: { Check },
	errors: { string }, -- errors logged by the game while the test ran
}

local TestRunner = {}

-- `takeErrors` returns the errors the game logged since the test began. One of them fails the test:
-- a feature that works but logs an error is broken somewhere.
function TestRunner.run(
	id: string,
	run: (context: Context) -> (),
	clock: () -> number,
	takeErrors: () -> { string }
): Result
	local checks: { Check } = {}
	local notes: { string } = {}
	-- Compared by identity, so no error message can be mistaken for these.
	local stopped = {}
	local skipReason: string? = nil

	local function check(isOk: boolean, text: string): boolean
		table.insert(checks, { isOk = isOk == true, text = text })
		return isOk == true
	end
	local context: Context = {
		check = check,
		need = function(isOk, text)
			if not check(isOk, text) then
				error(stopped, 0)
			end
		end,
		skip = function(reason)
			skipReason = reason
			error(stopped, 0)
		end,
		note = function(text)
			table.insert(notes, text)
		end,
	}

	local startedAt = clock()
	local succeeded, problem: unknown = pcall(function(): unknown
		run(context)
		return nil
	end)
	local seconds = math.round((clock() - startedAt) * 100) / 100
	local errors = takeErrors()

	local failures: { string } = {}
	for _, item in checks do
		if not item.isOk then
			table.insert(failures, item.text)
		end
	end
	if not succeeded and problem ~= stopped then
		table.insert(failures, `The test stopped: {problem}`)
	end
	for _, text in errors do
		table.insert(failures, `The game logged an error: {text}`)
	end

	local status: Status, detail: string
	if #failures > 0 then
		status, detail = "Failed", table.concat(failures, "; ")
	elseif skipReason then
		status, detail = "Skipped", skipReason
	elseif #checks == 0 then
		status, detail = "NotTested", "The test finished without checking anything"
	else
		status, detail = "Passed", `{#checks} checks`
	end
	if #notes > 0 then
		detail ..= `. {table.concat(notes, ", ")}`
	end
	return {
		id = id,
		status = status,
		detail = detail,
		seconds = seconds,
		checks = checks,
		errors = errors,
	}
end

return TestRunner
