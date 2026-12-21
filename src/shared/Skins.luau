--!strict
-- Sniper skins use three zones: receiver, barrel, stock.
-- Player skins carry a head / torso / legs palette for the turntable rig.

local Skins = {}

export type Zone = {
	color: { number },
	material: string,
}

export type Skin = {
	id: string,
	name: string,
	kind: string,
	rarity: string,
	starter: boolean,
	source: string,
	tag: string,
	badge: string,
	description: string,
	price: number,
	index: number,
	passTier: number,
	passTrack: string,
	zones: { [string]: Zone }?,
	palette: { [string]: { number } }?,
}

export type StagePart = {
	name: string,
	size: { number },
	offset: { number },
	color: { number },
	material: string,
	shape: string,
}

local SOURCE = {
	starter = { tag = "FREE", badge = "", starter = true },
	winter_wheel_1 = { tag = "WINTER EVENT #1", badge = "WINTER WHEEL #1", starter = false },
	frost_iron_pass = { tag = "FROST & IRON PASS", badge = "FROST & IRON PASS", starter = false },
	direct_shop = { tag = "DIRECT SHOP", badge = "SHOP", starter = false },
}

local function zone(r: number, g: number, b: number, material: string): Zone
	return { color = { r, g, b }, material = material }
end

local function skin(entry: Skin): Skin
	local meta = SOURCE[entry.source]
	entry.starter = meta.starter
	entry.tag = meta.tag
	entry.badge = meta.badge
	return entry
end

local LIST: { Skin } = {
	skin({
		id = "field_grey",
		name = "Field Grey",
		kind = "sniper",
		rarity = "Common",
		starter = true,
		source = "starter",
		tag = "",
		badge = "",
		description = "A plain field rifle. Receiver, barrel, and stock in service grey.",
		price = 0,
		index = 1,
		passTier = 0,
		passTrack = "",
		zones = {
			receiver = zone(0.45, 0.48, 0.46, "SmoothPlastic"),
			barrel = zone(0.22, 0.23, 0.24, "Metal"),
			stock = zone(0.32, 0.28, 0.22, "Wood"),
		},
		palette = nil,
	}),
	skin({
		id = "salt_flat",
		name = "Salt Flat",
		kind = "sniper",
		rarity = "Uncommon",
		starter = true,
		source = "starter",
		tag = "",
		badge = "",
		description = "Bleached metal and a pale stock for high-noon clips.",
		price = 0,
		index = 2,
		passTier = 0,
		passTrack = "",
		zones = {
			receiver = zone(0.82, 0.8, 0.74, "SmoothPlastic"),
			barrel = zone(0.72, 0.74, 0.78, "Metal"),
			stock = zone(0.9, 0.86, 0.78, "Wood"),
		},
		palette = nil,
	}),
	skin({
		id = "frostline",
		name = "Frostline",
		kind = "sniper",
		rarity = "Rare",
		starter = false,
		source = "winter_wheel_1",
		tag = "",
		badge = "",
		description = "Ice-blue receiver, a frosted barrel, and a pale stock.",
		price = 0,
		index = 3,
		passTier = 0,
		passTrack = "",
		zones = {
			receiver = zone(0.62, 0.82, 0.92, "Ice"),
			barrel = zone(0.75, 0.9, 0.95, "Glass"),
			stock = zone(0.8, 0.88, 0.92, "SmoothPlastic"),
		},
		palette = nil,
	}),
	skin({
		id = "ironwood",
		name = "Ironwood",
		kind = "sniper",
		rarity = "Epic",
		starter = false,
		source = "frost_iron_pass",
		tag = "",
		badge = "",
		description = "Dark iron furniture with a polished walnut stock.",
		price = 0,
		index = 4,
		passTier = 8,
		passTrack = "premium",
		zones = {
			receiver = zone(0.32, 0.34, 0.38, "DiamondPlate"),
			barrel = zone(0.55, 0.56, 0.58, "Metal"),
			stock = zone(0.36, 0.2, 0.12, "Wood"),
		},
		palette = nil,
	}),
	skin({
		id = "redline",
		name = "Redline",
		kind = "sniper",
		rarity = "Legendary",
		starter = false,
		source = "direct_shop",
		tag = "",
		badge = "",
		description = "A red receiver, black barrel, and a lacquered stock.",
		price = 400,
		index = 5,
		passTier = 0,
		passTrack = "",
		zones = {
			receiver = zone(0.72, 0.12, 0.14, "SmoothPlastic"),
			barrel = zone(0.08, 0.08, 0.09, "Metal"),
			stock = zone(0.15, 0.08, 0.08, "Wood"),
		},
		palette = nil,
	}),
	skin({
		id = "arcade_ace",
		name = "Arcade Ace",
		kind = "player",
		rarity = "Common",
		starter = true,
		source = "starter",
		tag = "",
		badge = "",
		description = "The default arcade jacket, bright and easy to read on a killcam.",
		price = 0,
		index = 6,
		passTier = 0,
		passTrack = "",
		zones = nil,
		palette = {
			head = { 0.96, 0.8, 0.68 },
			torso = { 0.15, 0.45, 0.85 },
			legs = { 0.12, 0.14, 0.2 },
		},
	}),
	skin({
		id = "ace_partner",
		name = "Ace Partner",
		kind = "player",
		rarity = "Uncommon",
		starter = true,
		source = "starter",
		tag = "",
		badge = "",
		description = "Partner colors: warm jacket, dark trousers, same readable silhouette.",
		price = 0,
		index = 7,
		passTier = 0,
		passTrack = "",
		zones = nil,
		palette = {
			head = { 0.9, 0.72, 0.58 },
			torso = { 0.85, 0.45, 0.18 },
			legs = { 0.18, 0.16, 0.16 },
		},
	}),
	skin({
		id = "winter_scout",
		name = "Winter Scout",
		kind = "player",
		rarity = "Rare",
		starter = false,
		source = "winter_wheel_1",
		tag = "",
		badge = "",
		description = "A pale parka and frost-grey kit from Winter Wheel #1.",
		price = 0,
		index = 8,
		passTier = 0,
		passTrack = "",
		zones = nil,
		palette = {
			head = { 0.93, 0.86, 0.8 },
			torso = { 0.82, 0.9, 0.94 },
			legs = { 0.35, 0.48, 0.58 },
		},
	}),
	skin({
		id = "knight_iron",
		name = "Knight of Iron",
		kind = "player",
		rarity = "Epic",
		starter = false,
		source = "frost_iron_pass",
		tag = "",
		badge = "",
		description = "Plate-grey armor cloth from the Frost & Iron pass.",
		price = 0,
		index = 9,
		passTier = 14,
		passTrack = "premium",
		zones = nil,
		palette = {
			head = { 0.8, 0.72, 0.64 },
			torso = { 0.45, 0.48, 0.52 },
			legs = { 0.22, 0.18, 0.16 },
		},
	}),
	skin({
		id = "neon_rack",
		name = "Neon Rack",
		kind = "player",
		rarity = "Legendary",
		starter = false,
		source = "direct_shop",
		tag = "",
		badge = "",
		description = "A shop-only neon jacket that reads on any killcam.",
		price = 600,
		index = 10,
		passTier = 0,
		passTrack = "",
		zones = nil,
		palette = {
			head = { 0.95, 0.78, 0.7 },
			torso = { 0.1, 0.95, 0.55 },
			legs = { 0.08, 0.08, 0.1 },
		},
	}),
}

local byId: { [string]: Skin } = {}
for _, entry in LIST do
	byId[entry.id] = entry
end

function Skins.all(): { Skin }
	return LIST
end

function Skins.get(id: string): Skin?
	return byId[id]
end

function Skins.ofKind(kind: string): { Skin }
	local out = {}
	for _, entry in LIST do
		if entry.kind == kind then
			table.insert(out, entry)
		end
	end
	return out
end

function Skins.asItem(entry: Skin)
	return {
		id = entry.id,
		name = entry.name,
		index = entry.index,
		starter = entry.starter,
		badge = entry.badge,
		description = entry.description,
		kind = entry.kind,
		rarity = entry.rarity,
		price = entry.price,
		source = entry.source,
		camera = "",
		hands = "",
	}
end

function Skins.zoneNames(): { string }
	return { "receiver", "barrel", "stock" }
end

function Skins.stageParts(entry: Skin): { StagePart }
	if entry.kind == "sniper" and entry.zones ~= nil then
		local zones = entry.zones
		return {
			{
				name = "receiver",
				size = { 0.9, 0.28, 0.22 },
				offset = { 0, 0.15, 0 },
				color = zones.receiver.color,
				material = zones.receiver.material,
				shape = "block",
			},
			{
				name = "barrel",
				size = { 1.35, 0.08, 0.08 },
				offset = { 1.05, 0.22, 0 },
				color = zones.barrel.color,
				material = zones.barrel.material,
				shape = "cylinder",
			},
			{
				name = "stock",
				size = { 0.55, 0.22, 0.16 },
				offset = { -0.7, 0.08, 0 },
				color = zones.stock.color,
				material = zones.stock.material,
				shape = "block",
			},
		}
	end
	local palette = entry.palette
	if palette == nil then
		return {}
	end
	return {
		{
			name = "head",
			size = { 0.45, 0.45, 0.45 },
			offset = { 0, 1.55, 0 },
			color = palette.head,
			material = "SmoothPlastic",
			shape = "block",
		},
		{
			name = "torso",
			size = { 0.7, 0.85, 0.4 },
			offset = { 0, 0.95, 0 },
			color = palette.torso,
			material = "SmoothPlastic",
			shape = "block",
		},
		{
			name = "legs",
			size = { 0.55, 0.7, 0.32 },
			offset = { 0, 0.28, 0 },
			color = palette.legs,
			material = "SmoothPlastic",
			shape = "block",
		},
	}
end

return Skins
