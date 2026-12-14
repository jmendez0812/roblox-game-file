--[[
	Minimal test helper. A spec file returns a list of named test functions; a test
	fails by throwing.
]]

export type Spec = { { name: string, run: () -> () } }

local TestKit = {}

function TestKit.equal(actual: any, expected: any, context: string?)
	if actual ~= expected then
		error(`{context or "value"}: expected {expected}, got {actual}`, 2)
	end
end

function TestKit.isTrue(value: boolean, context: string)
	if not value then
		error(`expected true: {context}`, 2)
	end
end

-- Asserts that at least one message contains `fragment`.
function TestKit.hasMessage(messages: { string }, fragment: string)
	for _, message in messages do
		if string.find(message, fragment, 1, true) then
			return
		end
	end
	error(`no message contains "{fragment}". Got: [{table.concat(messages, "; ")}]`, 2)
end

function TestKit.deepCopy<T>(value: T): T
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, child in value :: any do
		copy[key] = TestKit.deepCopy(child)
	end
	return copy :: any
end

return TestKit
