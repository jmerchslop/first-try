local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local root = process.cwd
if string.sub(root, -1) == "/" then
	root = string.sub(root, 1, -2)
end

local function loadDir(dir)
	local modules = {}
	local parent = {}
	setmetatable(parent, {
		__index = function(_, key)
			return modules[key]
		end,
	})
	for _, file in fs.readDir(dir) do
		if string.sub(file, -5) == ".luau" then
			local name = string.sub(file, 1, -6)
			modules[name] = {
				Name = name,
				Source = fs.readFile(dir .. "/" .. file),
			}
		end
	end

	local function requireModule(mod)
		if type(mod) ~= "table" or mod.Source == nil then
			error("bad require target")
		end
		if mod.Loaded ~= nil then
			return mod.Loaded
		end
		if mod.Loading then
			error("cyclic require: " .. mod.Name)
		end
		mod.Loading = true
		local baseEnv = {
			math = math,
			string = string,
			table = table,
			ipairs = ipairs,
			pairs = pairs,
			next = next,
			type = type,
			tostring = tostring,
			tonumber = tonumber,
			error = error,
			assert = assert,
			pcall = pcall,
			xpcall = xpcall,
			select = select,
			unpack = unpack,
			setmetatable = setmetatable,
			getmetatable = getmetatable,
			rawget = rawget,
			rawset = rawset,
			rawlen = rawlen,
			print = print,
			bit32 = bit32,
		}
		local env = setmetatable({
			script = {
				Name = mod.Name,
				Parent = parent,
			},
			require = requireModule,
		}, {
			__index = baseEnv,
		})
		local fn = luau.load(mod.Source, {
			debugName = mod.Name,
			environment = env,
		})
		local result = fn()
		mod.Loaded = result
		mod.Loading = false
		return result
	end

	local api = {}
	for name, mod in modules do
		api[name] = requireModule(mod)
	end
	return api
end

local api = loadDir(root .. "/src/shared")
local catalog = api.Catalog
if catalog == nil or catalog.count() ~= 45 then
	error("boot failed to load the 45-trick catalog")
end

print(string.format("boot ok: %d tricks, %d creator ids", catalog.count(), api.ModelIds.count()))

return {
	root = root,
	api = api,
}
