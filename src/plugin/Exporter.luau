-- Turns a report into text and gets it out of Studio.
local HttpService = game:GetService("HttpService")

local Html = require("../reporting/Html")
local Json = require("../core/Json")
local Markdown = require("../reporting/Markdown")
local Project = require("./Project")

local Exporter = {}

Exporter.FORMATS = { { "json", "JSON" }, { "md", "Markdown" }, { "html", "HTML" } }

function Exporter.text(report: any, format: string): string
	if format == "json" then
		return Json.encode(report, true)
	elseif format == "md" then
		return Markdown.render(report)
	end
	return Html.render(report)
end

function Exporter.fileName(report: any, format: string): string
	local label = string.gsub(if report.label ~= "" then report.label .. "-" else "", "[^%w%-%._]", "_")
	return `playcheck-{label}{report.runId}.{format}`
end

-- Keeps a copy inside the place as a ModuleScript that returns the text.
function Exporter.saveInPlace(report: any, format: string): (boolean, any)
	local text = Exporter.text(report, format)
	local level = "="
	while string.find(text, `]{level}]`, 1, true) do
		level ..= "="
	end
	local name = string.gsub(Exporter.fileName(report, format), "%.", "_")
	return Project.addModule(
		Project.REPORTS,
		name,
		`-- 3MD PlayCheck report. The text between the brackets is the {string.upper(format)} file.\nreturn [{level}[\n{text}]{level}]\n`
	)
end

-- Sends the report to the optional 3MD PlayCheck companion on this computer. It
-- only ever contacts localhost. Studio refuses the same address written as numbers.
function Exporter.sendToCompanion(report: any, format: string, port: number, token: string): (boolean, string)
	local ok, response = pcall(HttpService.RequestAsync, HttpService, {
		Url = `http://localhost:{port}/report?name={HttpService:UrlEncode(Exporter.fileName(report, format))}`,
		Method = "POST",
		Headers = { ["Content-Type"] = "text/plain", ["X-PlayCheck-Token"] = token },
		Body = Exporter.text(report, format),
	})
	if not ok then
		return false,
			`The companion could not be reached on port {port}. Start it with "node scripts/companion.mjs". If it is running, check that "Allow HTTP Requests" is on in Game Settings, Security. Studio said: {response}`
	elseif not response.Success then
		return false, `The companion refused the report: {response.Body}`
	end
	return true, response.Body
end

return Exporter
