--!strict
-- Creator Hub decal ids. Wide art uses a 768x432 thumb; icons use 420x420.
-- ImageLabels should set BackgroundTransparency = 1 and ScaleType Fit.

local UiArtIds = {}

UiArtIds.LogoFirstTry = 130633612053752
UiArtIds.BannerFrostAndIron = 76026729165715
UiArtIds.Icon2xLikes = 109150839584448
UiArtIds.IconExtraTry = 94716557596620
UiArtIds.IconSpinShard = 133805979313487
UiArtIds.IconSpinToken = 83163485269031
UiArtIds.WheelFrame = 87474133226243
UiArtIds.WheelHub = 139269212530492
UiArtIds.WheelPointer = 88202294782176

local ORDER = {
	"LogoFirstTry",
	"BannerFrostAndIron",
	"Icon2xLikes",
	"IconExtraTry",
	"IconSpinShard",
	"IconSpinToken",
	"WheelFrame",
	"WheelHub",
	"WheelPointer",
}

local WIDE = {
	LogoFirstTry = true,
	BannerFrostAndIron = true,
}

function UiArtIds.names(): { string }
	return ORDER
end

function UiArtIds.id(name: string): number?
	if name == "LogoFirstTry" then
		return UiArtIds.LogoFirstTry
	elseif name == "BannerFrostAndIron" then
		return UiArtIds.BannerFrostAndIron
	elseif name == "Icon2xLikes" then
		return UiArtIds.Icon2xLikes
	elseif name == "IconExtraTry" then
		return UiArtIds.IconExtraTry
	elseif name == "IconSpinShard" then
		return UiArtIds.IconSpinShard
	elseif name == "IconSpinToken" then
		return UiArtIds.IconSpinToken
	elseif name == "WheelFrame" then
		return UiArtIds.WheelFrame
	elseif name == "WheelHub" then
		return UiArtIds.WheelHub
	elseif name == "WheelPointer" then
		return UiArtIds.WheelPointer
	end
	return nil
end

function UiArtIds.isWide(name: string): boolean
	return WIDE[name] == true
end

function UiArtIds.thumb(name: string): string
	local assetId = UiArtIds.id(name)
	if assetId == nil then
		error("unknown ui art " .. name)
	end
	if UiArtIds.isWide(name) then
		return string.format("rbxthumb://type=Asset&id=%d&w=768&h=432", assetId)
	end
	return string.format("rbxthumb://type=Asset&id=%d&w=420&h=420", assetId)
end

function UiArtIds.image(name: string)
	return {
		name = name,
		id = UiArtIds.id(name),
		image = UiArtIds.thumb(name),
		backgroundTransparency = 1,
		scaleType = "Fit",
		wide = UiArtIds.isWide(name),
	}
end

return UiArtIds
