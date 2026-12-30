-- Runs the tests of core/ in whatever Lua loads this file. Start them with: node tools/test-core.js
-- FUZZBURY_FILES holds the files of core/ and tests/core/ as texts, since Luau can't read files.
-- Gives the number of tests that failed.

local compile = loadstring or load

local function read_file(path)
  return FUZZBURY_FILES[path] or error("not among the files: " .. path)
end

-- core/ gets only what every platform has. No clock, no chance, no files, no screen:
-- whoever reaches for one, or makes a global by mistake, gets an error here.
local allowed = {
  type = type, tostring = tostring, tonumber = tonumber, pairs = pairs, ipairs = ipairs, next = next,
  error = error, pcall = pcall,
  math = { floor = math.floor, min = math.min, max = math.max, type = math.type },
  string = {
    format = string.format, find = string.find, match = string.match, gmatch = string.gmatch,
    gsub = string.gsub, sub = string.sub, byte = string.byte, char = string.char,
  },
  table = { concat = table.concat, sort = table.sort },
}

local function load_plain(text, name, require_here)
  local world = { require = require_here }
  for key, value in pairs(allowed) do world[key] = value end
  setmetatable(world, {
    __index = function(_, key) error("core/ may not use: " .. tostring(key), 2) end,
    __newindex = function(_, key) error("core/ made a global: " .. tostring(key), 2) end,
  })
  if setfenv then return setfenv(assert(compile(text, "@" .. name)), world) end
  return assert(load(text, "@" .. name, "t", world))
end

-- A fresh core. `instead` replaces single files, such as { ["core.upgrades"] = { ... } }.
local function load_core(instead)
  local loaded = {}
  for name, value in pairs(instead or {}) do loaded[name] = value end
  local function require_here(name)
    if loaded[name] == nil then
      local path = string.gsub(name, "%.", "/") .. ".lua"
      loaded[name] = load_plain(read_file(path), path, require_here)()
    end
    return loaded[name]
  end
  return load_plain(read_file("core/init.lua"), "core/init.lua", require_here)()
end

-- The same row of numbers in every Lua: whole ones stay below 2^31, and what comes out has
-- 24 bits, which is all that a broken number holds on a pocket board.
local function chance(seed)
  local x, y, z = 1 + seed % 30268, 1 + seed % 30306, 1 + seed % 30322
  local function random()
    x, y, z = 171 * x % 30269, 172 * y % 30307, 170 * z % 30323
    return ((x + y) % 256 * 65536 + (y + z) % 256 * 256 + (z + x) % 256) / 16777216
  end
  for _ = 1, 10 do random() end
  return random
end

local tests, notes = {}, {}
local T = {
  test = function(name, body) tests[#tests + 1] = { name = name, body = body } end,
  note = function(text) notes[#notes + 1] = text end,
  load_core = load_core,
  load_plain = load_plain,
  read_file = read_file,
  chance = chance,
  plain = load_plain(read_file("core/plain.lua"), "core/plain.lua")(),
}
local function part(name)
  return assert(compile(read_file(name), "@" .. name))()(T)
end
part("tests/core/tests.lua")

local failed = 0
for _, one in ipairs(tests) do
  local fine, why = pcall(one.body)
  if not fine then
    failed = failed + 1
    print("  RED: " .. one.name .. "\n       " .. tostring(why))
  end
end

-- tools/test-core.js reads this line, and the story.
local small = math.maxinteger == 2147483647 and 16777216.0 + 1.0 == 16777216.0
print(string.format("%d passed, %d failed on %s", #tests - failed, failed,
  (jit and jit.version or _VERSION) .. (small and " with 32 bits" or "")))
for _, text in ipairs(notes) do print("  " .. text) end
for _, line in ipairs(part("tests/core/story.lua")) do print("story: " .. line) end
return failed
