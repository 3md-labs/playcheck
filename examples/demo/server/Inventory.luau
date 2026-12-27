-- Items a player carries, with a limit, plus saving through any store that has
-- GetAsync and SetAsync. Tests pass a mock store.
local Inventory = {}

Inventory.LIMIT = 3
local items: { [Player]: { string } } = {}

function Inventory.list(player: Player): { string } return items[player] or {} end

function Inventory.has(player: Player, item: string): boolean return table.find(Inventory.list(player), item) ~= nil end

function Inventory.give(player: Player, item: string): boolean
	local list = items[player] or {}
	if #list >= Inventory.LIMIT then return false end
	table.insert(list, item)
	items[player] = list
	return true
end

function Inventory.clear(player: Player) items[player] = nil end

function Inventory.save(player: Player, store: any): boolean return (pcall(store.SetAsync, store, `items_{player.UserId}`, Inventory.list(player))) end

function Inventory.load(player: Player, store: any) items[player] = store:GetAsync(`items_{player.UserId}`) or {} end

return Inventory
