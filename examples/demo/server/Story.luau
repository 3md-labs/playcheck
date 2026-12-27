-- A tiny scripted story: Arrival -> HideAndSeek -> Bedtime.
local Objectives = require("./Objectives")

local Story = {}

local changed = Instance.new("BindableEvent")
Story.changed = changed.Event

local scene = "Arrival"
local children = workspace.Demo.Children

local OBJECTIVES = { Arrival = "OpenTheDoor", HideAndSeek = "FindTheChildren", Bedtime = "Sleep" }

function Story.scene(): string return scene end

function Story.go(name: string)
	assert(OBJECTIVES[name], `Unknown scene {name}`)
	scene = name
	if name == "HideAndSeek" then
		for _, child in children:GetChildren() do
			child:SetAttribute("Found", false)
		end
	end
	Objectives.set(OBJECTIVES[name])
	changed:Fire(name)
end

function Story.found(): number
	local count = 0
	for _, child in children:GetChildren() do
		if child:GetAttribute("Found") then
			count += 1
		end
	end
	return count
end

function Story.find(child: Instance)
	if scene ~= "HideAndSeek" or child:GetAttribute("Found") then return end
	child:SetAttribute("Found", true)
	if Story.found() == #children:GetChildren() then
		Objectives.complete("FindTheChildren")
		task.wait(0.5) -- a beat before the next scene
		Story.go("Bedtime")
	end
end

function Story.start()
	for _, child in children:GetChildren() do
		child.HumanoidRootPart.Prompt.Triggered:Connect(function() Story.find(child) end)
	end
end

return Story
