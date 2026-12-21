--!strict

local Turntable = {}

Turntable.DEGREES_PER_SEC = 36

export type State = {
	open: boolean,
	connected: boolean,
	angle: number,
	itemId: string?,
	kind: string?,
	name: string,
	rarity: string,
	badge: string,
	price: number,
	description: string,
	context: string,
	actions: { string },
}

local function empty(): State
	return {
		open = false,
		connected = false,
		angle = 0,
		itemId = nil,
		kind = nil,
		name = "",
		rarity = "",
		badge = "",
		price = 0,
		description = "",
		context = "",
		actions = {},
	}
end

function Turntable.actions(owned: boolean, context: string, purchasable: boolean): { string }
	local list = {}
	if owned then
		table.insert(list, "EQUIP")
	elseif context == "shop" and purchasable then
		table.insert(list, "BUY")
	end
	table.insert(list, "CLOSE")
	return list
end

function Turntable.open(item: any, context: string, owned: boolean, purchasable: boolean): State
	return {
		open = true,
		connected = true,
		angle = 0,
		itemId = item.id,
		kind = item.kind,
		name = item.name,
		rarity = item.rarity or "",
		badge = item.badge or "",
		price = item.price or 0,
		description = item.description or "",
		context = context,
		actions = Turntable.actions(owned, context, purchasable),
	}
end

function Turntable.step(state: State, dt: number): State
	if not state.open or not state.connected then
		return state
	end
	local nextAngle = (state.angle + Turntable.DEGREES_PER_SEC * dt) % 360
	local copy = table.clone(state)
	copy.angle = nextAngle
	return copy
end

function Turntable.close(state: State): State
	local copy = table.clone(state)
	copy.open = false
	copy.connected = false
	copy.actions = {}
	return copy
end

function Turntable.closed(): State
	return empty()
end

return Turntable
