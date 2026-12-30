-- Runs the tests of core/ on the board's own Lua. Gives the number that failed.

local built_in = ...
local name = "tests/core/run.lua"

FUZZBURY_FILES = setmetatable({}, { __index = function(_, path) return built_in(path) end })
return assert(load(FUZZBURY_FILES[name], "@" .. name))()
