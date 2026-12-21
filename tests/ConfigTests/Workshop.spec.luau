local Workshop = require("../../src/shared/Config/Workshop")
local Test = require("../TestKit")
local stock = {
	paint = { colorHex = "#FFFFFF", finish = "Gloss" },
	parts = { Hood = "stock", Spoiler = "stock", Wheels = "stock", Exhaust = "stock" },
	suspension = "Stock",
}
return {
	{
		name = "unchanged cars need no pickup",
		run = function()
			Test.equal(#Workshop.route(stock, stock), 0)
		end,
	},
	{
		name = "combine all body parts and route other departments once",
		run = function()
			local draft = {
				paint = { colorHex = "#FFFFFF", finish = "Metallic" },
				parts = { Hood = "vent", Spoiler = "wing", Wheels = "race", Exhaust = "twin" },
				suspension = "Lowered",
			}
			Test.equal(
				table.concat(Workshop.route(stock, draft), ","),
				"Wheels,Paint,Suspension,Aero,Exhaust"
			)
			Test.equal(
				table.concat(Workshop.route(draft, stock), ","),
				"Wheels,Paint,Suspension,Aero,Exhaust"
			)
		end,
	},
	{
		name = "a muffler only needs the exhaust counter",
		run = function()
			local draft = table.clone(stock)
			draft.parts = table.clone(stock.parts)
			draft.parts.Exhaust = "sport"
			Test.equal(table.concat(Workshop.route(stock, draft), ","), "Exhaust")
		end,
	},
}
