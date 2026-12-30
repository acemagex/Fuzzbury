-- What the tests of core/ and of the game share, in whatever Lua loads this file: the files as texts, since not
-- every Lua can read files, a cage for them, and a chance that is the same everywhere.
--
-- FUZZBURY_FILES holds the texts. A file in the cage gets only what every platform has. No clock, no chance, no
-- files, no screen: whoever reaches for one, or makes a global by mistake, gets an error.

local compile = loadstring or load
local cage = {}

function cage.read_file(path)
  return FUZZBURY_FILES[path] or error("not among the files: " .. path)
end

-- For core/.
cage.rules = {
  type = type, tostring = tostring, tonumber = tonumber, pairs = pairs, ipairs = ipairs, next = next,
  error = error, pcall = pcall,
  math = { floor = math.floor, min = math.min, max = math.max, type = math.type },
  string = {
    format = string.format, find = string.find, match = string.match, gmatch = string.gmatch,
    gsub = string.gsub, sub = string.sub, byte = string.byte, char = string.char,
  },
  table = { concat = table.concat, sort = table.sort },
}

-- For game/. No sine and the like: each platform rounds them in its own way.
cage.game = {
  setmetatable = setmetatable,
  math = { abs = math.abs, ceil = math.ceil, sqrt = math.sqrt, huge = math.huge },
  string = { upper = string.upper, lower = string.lower },
  table = { remove = table.remove },
}
for key, value in pairs(cage.rules) do
  if type(value) == "table" then
    for name, one in pairs(value) do cage.game[key][name] = one end
  else
    cage.game[key] = value
  end
end

-- For content/ and the tables of the drawings: they are data and use nothing at all.
cage.data = {}

-- `text` as a function that reaches only what is `allowed`. `who` says in an error whose cage it is.
function cage.load(text, name, allowed, who, require_here)
  local world = { require = require_here }
  for key, value in pairs(allowed) do world[key] = value end
  setmetatable(world, {
    __index = function(_, key) error(who .. " may not use: " .. tostring(key), 2) end,
    __newindex = function(_, key) error(who .. " made a global: " .. tostring(key), 2) end,
  })
  if setfenv then return setfenv(assert(compile(text, "@" .. name)), world) end
  return assert(load(text, "@" .. name, "t", world))
end

-- The same row of numbers in every Lua: whole ones stay below 2^31, and what comes out has
-- 24 bits, which is all that a broken number holds on a pocket board.
function cage.chance(seed)
  local x, y, z = 1 + seed % 30268, 1 + seed % 30306, 1 + seed % 30322
  local function random()
    x, y, z = 171 * x % 30269, 172 * y % 30307, 170 * z % 30323
    return ((x + y) % 256 * 65536 + (y + z) % 256 * 256 + (z + x) % 256) / 16777216
  end
  for _ = 1, 10 do random() end
  return random
end

-- Which Lua this is, as tools/test-luas.js expects it.
local small = math.maxinteger == 2147483647 and 16777216.0 + 1.0 == 16777216.0
cage.lua = (jit and jit.version or _VERSION) .. (small and " with 32 bits" or "")

return cage
