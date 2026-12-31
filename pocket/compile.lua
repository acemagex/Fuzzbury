-- Compiles files for a board: Lua 5.5 with 32 bits on a PC makes the same code as the board's own.
-- files.js starts it with a folder: 1.lua, 2.lua and so on there become 1.code, and names.txt says what each is called.
-- The numbers of the lines stay in, 26 KB for the whole game, so that an error says where it happened.

local folder = ...
assert(math.maxinteger == 2147483647, "this Lua doesn't count with 32 bits")

local number = 0
for name in io.lines(folder .. "/names.txt") do
  number = number + 1
  local start = folder .. "/" .. number
  local from = assert(io.open(start .. ".lua", "rb"))
  local run = assert(load(from:read("a"), "@" .. name, "t"))
  from:close()
  local to = assert(io.open(start .. ".code", "wb"))
  to:write(string.dump(run))
  to:close()
end
