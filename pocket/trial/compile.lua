-- Compiles files for a board: Lua 5.5 with 32 bits on a PC makes the same code as the board's own.
-- gather.js starts it with a folder: 1.lua, 2.lua and so on there become 1.code (without line numbers) and 1.lines (with
-- them). names.txt says what each is called.

local folder = ...
assert(math.maxinteger == 2147483647, "this Lua doesn't count with 32 bits")

local number = 0
for name in io.lines(folder .. "/names.txt") do
  number = number + 1
  local start = folder .. "/" .. number
  local from = assert(io.open(start .. ".lua", "rb"))
  local run = assert(load(from:read("a"), "@" .. name, "t"))
  from:close()
  for ending, strip in pairs({ code = true, lines = false }) do
    local to = assert(io.open(start .. "." .. ending, "wb"))
    to:write(string.dump(run, strip))
    to:close()
  end
end
