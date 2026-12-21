--!strict

local SelectBoard = {}

export type Item = {
	id: string,
	name: string,
	index: number,
	starter: boolean,
	badge: string,
	description: string,
	kind: string,
	rarity: string,
	price: number,
	source: string,
	camera: string,
	hands: string,
}

export type Row = {
	item: Item,
	owned: boolean,
	dimmed: boolean,
	badge: string?,
	index: number,
}

local FILTERS = { ALL = true, UNLOCKED = true, LOCKED = true }

function SelectBoard.filters(): { string }
	return { "ALL", "UNLOCKED", "LOCKED" }
end

function SelectBoard.visible(items: { Item }, filter: string, owns: (Item) -> boolean): { Row }
	if not FILTERS[filter] then
		filter = "ALL"
	end
	local rows: { Row } = {}
	for _, item in items do
		local owned = owns(item)
		local include = filter == "ALL" or (filter == "UNLOCKED" and owned) or (filter == "LOCKED" and not owned)
		if include then
			table.insert(rows, {
				item = item,
				owned = owned,
				dimmed = not owned,
				badge = if owned then nil else item.badge,
				index = item.index,
			})
		end
	end
	table.sort(rows, function(a: Row, b: Row): boolean
		if a.owned ~= b.owned then
			return a.owned
		end
		return a.index < b.index
	end)
	return rows
end

function SelectBoard.activate(item: Item, owned: boolean): { action: string, id: string, badge: string, text: string }
	if not owned then
		local badge = if item.badge ~= "" then item.badge else item.source
		return {
			action = "source",
			id = item.id,
			badge = badge,
			text = "Unlock from " .. badge,
		}
	end
	return {
		action = "equip",
		id = item.id,
		badge = "",
		text = item.name,
	}
end

return SelectBoard
