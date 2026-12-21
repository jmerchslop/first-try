--!strict
-- 18-slice winter disc. Frame sits above the wedges, the hub is centered,
-- and the pointer is pinned at 12 o'clock above the frame.

local Catalog = require(script.Parent.Catalog)

local WinterWheel = {}

WinterWheel.SLICES = 18

export type Layer = {
	name: string,
	art: string?,
	zIndex: number,
	anchor: { number }?,
	position: { number }?,
}

function WinterWheel.slices(): { string }
	local pool = {}
	for _, trick in Catalog.bySource("winter_wheel_1") do
		table.insert(pool, trick.id)
	end
	local slices = {}
	for index = 1, WinterWheel.SLICES do
		slices[index] = pool[((index - 1) % #pool) + 1]
	end
	return slices
end

function WinterWheel.layers(): { Layer }
	return {
		{ name = "disc", art = nil, zIndex = 1, anchor = { 0.5, 0.5 }, position = { 0.5, 0.5 } },
		{ name = "frame", art = "WheelFrame", zIndex = 3, anchor = { 0.5, 0.5 }, position = { 0.5, 0.5 } },
		{ name = "hub", art = "WheelHub", zIndex = 4, anchor = { 0.5, 0.5 }, position = { 0.5, 0.5 } },
		{ name = "pointer", art = "WheelPointer", zIndex = 5, anchor = { 0.5, 0.5 }, position = { 0.5, 0.08 } },
	}
end

function WinterWheel.step(angle: number, dt: number): number
	return (angle + 48 * dt) % 360
end

return WinterWheel
