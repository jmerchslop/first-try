local boot = require("./boot")
local spec = require("./slice39_spec")
local passed = spec(boot)
print("slice 39 specs " .. tostring(passed))
