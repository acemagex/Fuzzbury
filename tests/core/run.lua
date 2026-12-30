-- Runs the tests of core/ in whatever Lua loads this file. Start them with: node tools/test-core.js
-- FUZZBURY_ROOT is the folder of the repository. Gives the number of tests that failed.

local root = FUZZBURY_ROOT

local function read_file(path)
  local file, why = io.open(root .. "/" .. path, "rb")
  if not file then error("can't read " .. tostring(why)) end
  local text = file:read("*a")
  file:close()
  return text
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
  if setfenv then
    local chunk = assert(loadstring(text, "@" .. name))
    return setfenv(chunk, world)
  end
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

local tests, notes = {}, {}
dofile(root .. "/tests/core/tests.lua")({
  test = function(name, body) tests[#tests + 1] = { name = name, body = body } end,
  note = function(text) notes[#notes + 1] = text end,
  load_core = load_core,
  load_plain = load_plain,
  read_file = read_file,
})

local failed = 0
for _, one in ipairs(tests) do
  local fine, why = pcall(one.body)
  if not fine then
    failed = failed + 1
    io.write("  RED: ", one.name, "\n       ", tostring(why), "\n")
  end
end
io.write(string.format("%d passed, %d failed on %s\n", #tests - failed, failed, jit and jit.version or _VERSION))
for _, text in ipairs(notes) do io.write("  ", text, "\n") end
io.flush()
return failed
