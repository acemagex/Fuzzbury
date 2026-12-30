-- Runs the trial on a PC's Lua. gather.js puts it behind the texts of all files.

local compile = loadstring or load
local files = FUZZBURY_FILES
local widths = compile(files["letters.lua"])()
local on = { verbose = FUZZBURY_VERBOSE }

-- What game/ and content/ use beyond the cage that core/ lives in (tests/core/run.lua).
local CAGE = {}
for name in string.gmatch([[type tostring tonumber pairs ipairs next error pcall math string table
  math.floor math.min math.max math.type string.format string.find string.match string.gmatch string.gsub string.sub
  string.byte string.char table.concat table.sort]], "%S+") do CAGE[name] = true end
local beyond = {}
local function watched(real, before)
  return setmetatable({}, {
    __index = function(_, key)
      local value, name = real[key], before .. key
      if not CAGE[name] then beyond[name] = true end
      if before == "" and (key == "string" or key == "math" or key == "table") then return watched(value, key .. ".") end
      return value
    end,
    __newindex = function(_, key, value)
      beyond["the global " .. key] = true
      real[key] = value
    end,
  })
end

function on.load(path)
  local text = not FUZZBURY_REPAIRED and files["plain/" .. path] or files[path]
  if not text then return nil end
  local shared = string.find(path, "^game/") or string.find(path, "^content/")
  local world = shared and watched(_G, "")
  if world and not setfenv then return assert(load(text, "@" .. path, "t", world)) end
  local run = assert(compile(text, "@" .. path))
  return world and setfenv(run, world) or run
end

function on.list(folder)
  local names = {}
  for path in pairs(files) do
    local name = string.sub(path, 1, #folder + 1) == folder .. "/" and string.sub(path, #folder + 2)
    if name and not string.find(name, "/") then names[#names + 1] = name end
  end
  return names
end

local function nothing() end
on.platform = {
  open = function() return "it" end, frame = nothing, fill = nothing, picture = nothing, text = nothing, clip = nothing,
  start = nothing, finish = nothing,
  width = function(text)
    local all = 0
    for i = 1, #text do all = all + (widths[string.byte(text, i)] or 0) + widths.gap end
    return all
  end,
}
on.memory = function(what) print(string.format("MEMORY %s: %.0f KB", what, collectgarbage("count"))) end
on.slot = function(_, f) f() end
on.report, on.picture = nothing, nothing

local real_require = require
local play = assert(compile(files["pocket/trial/play.lua"], "@pocket/trial/play.lua"))(on)
local function try(what, f, ...)
  local fine, why = pcall(f, ...)
  if not fine then print("BROKE " .. what .. ": " .. tostring(why)) end
end
for _, board in ipairs(play.boards) do try("the days on " .. board.name, play.story, board) end
if not FUZZBURY_VERBOSE then
  try("the clocks", play.clocks)
  try("the pictures", play.pictures, play.boards[1])
  try("the work", play.work, play.boards[1], "")
end
require = real_require
local names = {}
for name in pairs(beyond) do names[#names + 1] = name end
table.sort(names)
print("BEYOND the cage of core/: " .. table.concat(names, ", "))
