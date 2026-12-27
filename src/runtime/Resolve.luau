-- Turns a path such as "Workspace.Door.Prompt" into an Instance. Use "/" as the
-- separator when a name contains a dot. "$player", "$character" and "$gui"
-- stand for the chosen player's objects.
local Players = game:GetService("Players")

local Resolve = {}

function Resolve.split(path: string): { string } return string.split(path, if string.find(path, "/", 1, true) then "/" else ".") end

function Resolve.find(path: any, player: Player?): Instance?
	if typeof(path) == "Instance" then
		return path
	elseif type(path) ~= "string" or path == "" then
		return nil
	end
	local parts = Resolve.split(path)
	local first = parts[1]
	local current: Instance?
	local start = 2
	if string.sub(first, 1, 1) == "$" then
		local owner = player or Players:GetPlayers()[1]
		if not owner then
			return nil
		elseif first == "$player" then
			current = owner
		elseif first == "$character" then
			current = owner.Character
		elseif first == "$gui" then
			current = owner:FindFirstChildOfClass("PlayerGui")
		end
	else
		if first == "game" then
			first = parts[2]
			start = 3
			if not first then return game end
		end
		if first == "workspace" then first = "Workspace" end
		current = game:FindFirstChild(first)
		if not current then
			-- FindService never creates a service, unlike GetService.
			local ok, service = pcall(game.FindService, game, first)
			current = if ok then service else nil
		end
	end
	for index = start, #parts do
		if not current then return nil end
		current = current:FindFirstChild(parts[index])
	end
	return current
end

-- The point to walk to or teleport beside.
function Resolve.position(value: any, player: Player?): Vector3?
	if typeof(value) == "Vector3" then
		return value
	elseif typeof(value) == "CFrame" then
		return value.Position
	end
	local instance = Resolve.find(value, player)
	while instance and instance ~= game do
		if instance:IsA("PVInstance") and not instance:IsA("WorldRoot") then
			return instance:GetPivot().Position
		elseif instance:IsA("Attachment") then
			return instance.WorldPosition
		end
		instance = instance.Parent
	end
	return nil
end

return Resolve
