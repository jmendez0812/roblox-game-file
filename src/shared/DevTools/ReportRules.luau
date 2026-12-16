--[[
	What a playtest report may contain. The server runs `parse` on everything a client sends, so it
	accepts any input without throwing, and keeps only fields it knows, within set sizes.

	Reports are saved and sent, so they hold only strings, numbers, booleans and tables.
]]

local DevToolsConfig = require("../Config/DevToolsConfig")
local Types = require("../Types")

export type Choice = { id: string, label: string }

-- One moment of the flight recorder. Arrays, because names would triple a report's size.
-- In order: the names in SAMPLE_FIELDS.
export type Sample = { number }

-- What the player's device measured. Useful, but a modified client can invent all of it.
export type ClientDiagnostics = {
	numbers: { [string]: number },
	words: { [string]: string },
	logs: { string },
	samples: { Sample },
}
export type Submission = {
	category: string,
	severity: string,
	description: string,
	details: string,
	client: ClientDiagnostics,
}

export type ReportVehicle = {
	id: string,
	x: number,
	y: number,
	z: number,
	yaw: number,
	velocityX: number,
	velocityY: number,
	velocityZ: number,
	speed: number,
	upright: number, -- 1 is upright, -1 is on its roof
	isDriven: boolean,
	isAnchored: boolean,
	tuning: string,
}
-- What the server measured itself.
export type ServerDiagnostics = {
	gameVersion: string,
	placeVersion: number,
	sessionId: string,
	place: string,
	x: number,
	y: number,
	z: number,
	yaw: number,
	vehicle: ReportVehicle?,
	nearby: { string },
	ping: number,
	heartbeat: number,
	players: number,
	logs: { string },
}
export type Summary = {
	id: string,
	time: number,
	userId: number,
	userName: string,
	category: string,
	severity: string,
	status: string,
	place: string,
	title: string,
}
export type Report = {
	summary: Summary,
	description: string,
	details: string,
	server: ServerDiagnostics,
	client: ClientDiagnostics,
}
export type Filter = { category: string?, severity: string?, status: string?, search: string? }

local ReportRules = {}

ReportRules.CATEGORIES = {
	{ id = "Handling", label = "Car Handling / Stuck" },
	{ id = "Collision", label = "Map / Collision" },
	{ id = "Interface", label = "UI / Prompts" },
	{ id = "Performance", label = "Lag / FPS" },
	{ id = "Visual", label = "Visual Issue" },
	{ id = "Gameplay", label = "Gameplay Issue" },
	{ id = "Suggestion", label = "Suggestion" },
	{ id = "General", label = "General Feedback" },
} :: { Choice }

ReportRules.SEVERITIES = {
	{ id = "Minor", label = "Minor" },
	{ id = "Annoying", label = "Annoying" },
	{ id = "GameBreaking", label = "Game-Breaking" },
} :: { Choice }

ReportRules.STATUSES = {
	{ id = "Open", label = "Open" },
	{ id = "Investigating", label = "Investigating" },
	{ id = "Fixed", label = "Fixed" },
	{ id = "Closed", label = "Closed" },
} :: { Choice }

ReportRules.SAMPLE_FIELDS = {
	"age", -- seconds before the report
	"x",
	"y",
	"z",
	"speed",
	"grounded", -- wheels on the ground, or -1 on foot
	"throttle",
	"brake",
	"steer",
	"fps",
}
local NUMBER_FIELDS = {
	"fps",
	"frameMs",
	"pingMs",
	"memoryMb",
	"receiveKbps",
	"screenWidth",
	"screenHeight",
	"groundedWheels",
	"gear",
	"cameraX",
	"cameraY",
	"cameraZ",
	"uptime",
}
local WORD_FIELDS = { "device", "input", "activity", "screenshot", "quality", "locale" }
local MAX_WORD = 60
local MAX_NUMBER = 1e6
local TITLE_LENGTH = 60
local ID_LETTERS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

function ReportRules.isChoice(choices: { Choice }, id: unknown): boolean
	for _, choice in choices do
		if choice.id == id then
			return true
		end
	end
	return false
end

function ReportRules.labelOf(choices: { Choice }, id: string): string
	for _, choice in choices do
		if choice.id == id then
			return choice.label
		end
	end
	return id
end

-- Valid text without control characters, at most `limit` bytes, never cut inside a letter.
function ReportRules.cleanText(value: unknown, limit: number): string
	if type(value) ~= "string" then
		return ""
	end
	-- Stops a huge string from being scanned as a whole.
	local text = string.sub(value, 1, limit)
	while #text > 0 and not utf8.len(text) do
		local _, badByte = utf8.len(text)
		text = string.sub(text, 1, (badByte :: number) - 1)
	end
	text = string.gsub(text, "[%z\1-\9\11-\31\127]", " ")
	return (string.gsub(string.gsub(text, "^%s+", ""), "%s+$", ""))
end

local function cleanNumber(value: unknown): number?
	if type(value) ~= "number" or value ~= value or math.abs(value) > MAX_NUMBER then
		return nil
	end
	return math.round(value * 100) / 100
end

local function parseLogs(value: unknown): { string }
	local limits = DevToolsConfig.report
	local lines: { string } = {}
	if type(value) == "table" then
		for index = 1, limits.maxLogLines do
			local line = ReportRules.cleanText((value :: any)[index], limits.maxLogLength)
			if line ~= "" then
				table.insert(lines, line)
			end
		end
	end
	return lines
end

local function parseSamples(value: unknown): { Sample }
	local recorder = DevToolsConfig.recorder
	local samples: { Sample } = {}
	if type(value) ~= "table" then
		return samples
	end
	for index = 1, recorder.seconds * recorder.samplesPerSecond do
		local raw = (value :: any)[index]
		if type(raw) ~= "table" then
			break
		end
		local sample: Sample = {}
		for field = 1, #ReportRules.SAMPLE_FIELDS do
			sample[field] = cleanNumber(raw[field]) or 0
		end
		table.insert(samples, sample)
	end
	return samples
end

local function parseClient(value: unknown): ClientDiagnostics
	local raw: any = if type(value) == "table" then value else {}
	local numbers: { [string]: number } = {}
	local words: { [string]: string } = {}
	if type(raw.numbers) == "table" then
		for _, field in NUMBER_FIELDS do
			numbers[field] = cleanNumber(raw.numbers[field]) :: any
		end
	end
	if type(raw.words) == "table" then
		for _, field in WORD_FIELDS do
			local word = ReportRules.cleanText(raw.words[field], MAX_WORD)
			if word ~= "" then
				words[field] = word
			end
		end
	end
	return {
		numbers = numbers,
		words = words,
		logs = parseLogs(raw.logs),
		samples = parseSamples(raw.samples),
	}
end

function ReportRules.parse(value: unknown): Types.RemoteResult<Submission>
	if type(value) ~= "table" then
		return { ok = false, error = "InvalidReport" }
	end
	local raw = value :: any
	if not ReportRules.isChoice(ReportRules.CATEGORIES, raw.category) then
		return { ok = false, error = "InvalidCategory" }
	end
	if not ReportRules.isChoice(ReportRules.SEVERITIES, raw.severity) then
		return { ok = false, error = "InvalidSeverity" }
	end
	local limits = DevToolsConfig.report
	local description = ReportRules.cleanText(raw.description, limits.maxDescription)
	if #description < limits.minDescription then
		return { ok = false, error = "DescriptionTooShort" }
	end
	return {
		ok = true,
		value = {
			category = raw.category,
			severity = raw.severity,
			description = description,
			details = ReportRules.cleanText(raw.details, limits.maxDetails),
			client = parseClient(raw.client),
		},
	}
end

-- Like "R261215-174502-K7QF": sorts by time and is short enough to read out loud.
function ReportRules.makeId(time: number, random: (low: number, high: number) -> number): string
	local suffix = ""
	for _ = 1, 4 do
		local index = random(1, #ID_LETTERS)
		suffix ..= string.sub(ID_LETTERS, index, index)
	end
	return `R{os.date("!%y%m%d-%H%M%S", time)}-{suffix}`
end

function ReportRules.isId(value: unknown): boolean
	return type(value) == "string"
		and #value == 19
		and string.match(value, "^R%d%d%d%d%d%d%-%d%d%d%d%d%d%-%w%w%w%w$") ~= nil
end

-- The day a report belongs to, which names the saved list it is in.
function ReportRules.dayOf(time: number): string
	return os.date("!%y%m%d", time) :: string
end

function ReportRules.title(description: string): string
	local line = string.gsub(description, "%s+", " ")
	if #line <= TITLE_LENGTH then
		return line
	end
	return `{ReportRules.cleanText(line, TITLE_LENGTH)}...`
end

-- Missing or unknown filters match everything.
function ReportRules.matches(summary: Summary, filter: Filter): boolean
	if filter.category and filter.category ~= summary.category then
		return false
	end
	if filter.severity and filter.severity ~= summary.severity then
		return false
	end
	if filter.status and filter.status ~= summary.status then
		return false
	end
	local search = filter.search
	if search and search ~= "" then
		local text = string.lower(`{summary.id} {summary.userName} {summary.title} {summary.place}`)
		return string.find(text, string.lower(search), 1, true) ~= nil
	end
	return true
end

return ReportRules
