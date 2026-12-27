local Objectives = require("./Objectives")
local Story = require("./Story")

local Doors = {}
local door = workspace.Demo.Door
local closed = door.CFrame

function Doors.setOpen(open: boolean)
	door:SetAttribute("Open", open)
	door.CanCollide = not open
	door.Transparency = if open then 0.6 else 0
	door.CFrame = if open then closed * CFrame.new(0, 9, 0) else closed
	door.Prompt.ActionText = if open then "Close" else "Open"
end

function Doors.start()
	door.Prompt.Triggered:Connect(function()
		Doors.setOpen(not door:GetAttribute("Open"))
		if door:GetAttribute("Open") and Story.scene() == "Arrival" then
			Objectives.complete("OpenTheDoor")
			Story.go("HideAndSeek")
		end
	end)
end

return Doors
