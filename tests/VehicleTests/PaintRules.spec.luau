local PaintConfig = require("../../src/shared/Config/PaintConfig")
local PaintRules = require("../../src/shared/Vehicles/PaintRules")
local TestKit = require("../TestKit")

local function expectRejected(value: any, expectedError: string)
	local result = PaintRules.parse(value)
	TestKit.equal(result.ok, false, "ok")
	if not result.ok then
		TestKit.equal(result.error, expectedError)
	end
end

return {
	{
		name = "accepts valid paint and normalizes the color to upper case",
		run = function()
			local result = PaintRules.parse({ colorHex = "#1b4fd6", finish = "Metallic" })
			assert(result.ok, "expected paint to be accepted")
			TestKit.equal(result.value.colorHex, "#1B4FD6")
			TestKit.equal(result.value.finish, "Metallic")
		end,
	},
	{
		name = "returns a new table without extra client fields",
		run = function()
			local sent = { colorHex = "#FFFFFF", finish = "Gloss", price = -1 }
			local result = PaintRules.parse(sent)
			assert(result.ok, "expected paint to be accepted")
			TestKit.equal((result.value :: any).price, nil, "extra field")
			TestKit.isTrue(result.value :: any ~= sent, "result is a copy")
		end,
	},
	{
		name = "rejects values that are not paint tables",
		run = function()
			for _, value in { 5, "#FFFFFF", true, {} } :: { any } do
				TestKit.equal(PaintRules.parse(value).ok, false, `{value}`)
			end
			expectRejected(nil, "InvalidPaint")
		end,
	},
	{
		name = "rejects malformed colors",
		run = function()
			for _, color in { "blue", "#FFF", "#GGGGGG", "#FFFFFF\n", "#FFFFFF0", 5, {} } :: { any } do
				expectRejected({ colorHex = color, finish = "Gloss" }, "InvalidColor")
			end
		end,
	},
	{
		name = "rejects finishes that are unknown or not available yet",
		run = function()
			for _, finish in { "Sparkly", "Chrome", "", 1, {} } :: { any } do
				expectRejected({ colorHex = "#FFFFFF", finish = finish }, "InvalidFinish")
			end
			expectRejected({ colorHex = "#FFFFFF", finish = 0 / 0 }, "InvalidFinish")
			expectRejected({ colorHex = "#FFFFFF" }, "InvalidFinish")
		end,
	},
	{
		name = "every swatch and finish offered to players is accepted",
		run = function()
			TestKit.isTrue(#PaintConfig.swatches > 0, "there are swatches")
			for _, swatch in PaintConfig.swatches do
				for _, finish in PaintConfig.finishOrder do
					local result = PaintRules.parse({ colorHex = swatch.colorHex, finish = finish })
					TestKit.isTrue(result.ok, `{swatch.name} {finish}`)
				end
			end
		end,
	},
	{
		name = "finish order lists every available finish exactly once",
		run = function()
			local seen = {}
			for _, finish in PaintConfig.finishOrder do
				TestKit.isTrue(not seen[finish], `{finish} listed once`)
				TestKit.isTrue(PaintConfig.finishes[finish] ~= nil, `{finish} is defined`)
				seen[finish] = true
			end
			for finish in PaintConfig.finishes do
				TestKit.isTrue(seen[finish], `{finish} is in finishOrder`)
			end
		end,
	},
}
