local Rules = require("../../src/shared/Matchmaking/RoundRules")
local TestKit = require("../TestKit")
return {
	{
		name = "scores three integer ratings and rejects malformed ballots",
		run = function()
			TestKit.equal(
				math.round((Rules.score({ style = 5, theme = 4, creativity = 4 }) or 0) * 100),
				440
			)
			for _, bad in { "5", 0, 6, 1.5, 0 / 0, math.huge, true, {} } do
				TestKit.equal(Rules.score({ style = bad, theme = 5, creativity = 4 }), nil)
			end
			TestKit.equal(Rules.score({ style = 5, theme = 4 }), nil)
			TestKit.equal(Rules.score(false), nil)
		end,
	},
	{
		name = "average votes and award shared places on equal scores",
		run = function()
			local entries = {}
			for i, votes in { { 3, 4 }, { 4 }, { 5, 3 }, {} } do
				table.insert(
					entries,
					{ player = { DisplayName = tostring(i) }, slot = i, votes = votes }
				)
			end
			local rows = Rules.ranking(entries)
			TestKit.equal(rows[1].slot, 2)
			TestKit.equal(rows[2].rank, 1)
			TestKit.equal(rows[3].rank, 3)
			TestKit.equal(rows[3].score, 350)
			TestKit.equal(rows[4].count, 0)
		end,
	},
}
