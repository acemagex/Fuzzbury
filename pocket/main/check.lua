-- Runs the tests of core/ on the board's own Lua. Gives the number that failed.
-- The tests read files, and here those are built into the program.

local built_in = ...

local function text_of(path)
  return built_in((string.gsub(path, "^%./", "")))
end

io.open = function(path)
  local text = text_of(path)
  if not text then return nil, path .. ": not built in" end
  return { read = function() return text end, close = function() end }
end

dofile = function(path)
  return assert(load(assert(text_of(path), path), "@" .. path))()
end

FUZZBURY_ROOT = "."
return dofile("./tests/core/run.lua")
