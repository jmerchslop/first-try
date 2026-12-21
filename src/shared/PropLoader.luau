--!strict
-- Load a Creator Store prop when it is cached and the load succeeds.
-- Any miss uses the procedural recipe, then the same upright fitted pivot.

local ModelIds = require(script.Parent.ModelIds)
local PropLayout = require(script.Parent.PropLayout)
local PropRecipes = require(script.Parent.PropRecipes)

local PropLoader = {}

export type LoadDeps = {
	isCached: (number) -> boolean,
	loadAsset: (number) -> (boolean, any),
	build: (string) -> any,
}

export type LoadResult = {
	source: string,
	assetId: number?,
	model: any,
	fit: any,
	parts: { PropRecipes.Part },
}

function PropLoader.load(trickId: string, deps: LoadDeps): LoadResult
	local fit = PropLayout.fit(trickId)
	local parts = PropRecipes.parts(trickId)
	local assetId = ModelIds.get(trickId)
	if assetId ~= nil and deps.isCached(assetId) then
		local ok, model = deps.loadAsset(assetId)
		if ok and model ~= nil then
			return {
				source = "creator",
				assetId = assetId,
				model = model,
				fit = fit,
				parts = parts,
			}
		end
	end
	return {
		source = "procedural",
		assetId = assetId,
		model = deps.build(trickId),
		fit = fit,
		parts = parts,
	}
end

return PropLoader
