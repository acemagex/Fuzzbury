-- Runs the tests of core/ in whatever Lua loads this file. Start them with: node tools/test-luas.js
-- FUZZBURY_FILES holds the files of core/ and tests/core/ as texts, see cage.lua.
-- Gives the number of tests that failed.

local cage = assert((loadstring or load)(FUZZBURY_FILES["tests/core/cage.lua"], "@tests/core/cage.lua"))()
local read_file, chance = cage.read_file, cage.chance

local function load_plain(text, name, require_here)
  return cage.load(text, name, cage.rules, "core/", require_here)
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
  return assert((loadstring or load)(read_file(name), "@" .. name))()(T)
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

-- tools/test-luas.js reads this line, and the story.
print(string.format("%d passed, %d failed on %s", #tests - failed, failed, cage.lua))
for _, text in ipairs(notes) do print("  " .. text) end
for _, line in ipairs(part("tests/core/story.lua")) do print("story: " .. line) end
return failed
