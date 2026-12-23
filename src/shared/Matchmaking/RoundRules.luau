local config = require("../Config/GameConfig").voting
local RoundRules = {}

function RoundRules.score(values: any): number?
	if type(values) ~= "table" then
		return nil
	end
	local total = 0
	for key, weight in config.weights :: { [string]: number } do
		local n = values[key]
		if type(n) ~= "number" or n % 1 ~= 0 or n < config.minRating or n > config.maxRating then
			return nil
		end
		total += n * weight
	end
	return total
end

function RoundRules.ranking(entries: { any }): { any }
	local rows = {}
	for _, entry in entries do
		local sum, count = 0, 0
		for _, score in entry.votes do
			sum += score
			count += 1
		end
		table.insert(rows, {
			name = entry.player.DisplayName,
			slot = entry.slot,
			score = if count > 0 then math.round(100 * sum / count) else 0,
			count = count,
		})
	end
	table.sort(rows, function(a, b)
		if a.score == b.score then
			return a.slot < b.slot
		end
		return a.score > b.score
	end)
	for i, row in rows do
		row.rank = if i > 1 and rows[i - 1].score == row.score then rows[i - 1].rank else i
	end
	return rows
end
return RoundRules
