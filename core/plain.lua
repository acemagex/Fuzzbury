-- Small helpers that behave alike in Lua 5.1, LuaJIT, Luau and Lua 5.5.

local plain = {}

-- The largest whole number that every device can hold: pocket boards have 32 bits.
local MOST = 2147483647
plain.most = MOST

-- Since Lua 5.3 whole and broken numbers are two kinds, and "%d" suits the whole ones.
-- Before, "%d" can be too short; on a 32-bit board "%.0f" would round.
local DIGITS = math.type and "%d" or "%.0f"

function plain.digits(number)
  return string.format(DIGITS, number)
end

-- The whole number in a text, or nil.
function plain.whole(text)
  if type(text) ~= "string" or #text > 10 or not string.find(text, "^[0-9]+$") then return nil end
  local number = tonumber(text)
  if number > MOST then return nil end
  return number
end

function plain.add(a, b)
  if a > MOST - b then return MOST end
  return a + b
end

function plain.share(whole, percent)
  return math.floor(whole * percent / 100)
end

-- A whole number from low to high. `random` is handed in and gives 0 up to, but not, 1.
-- It is cut into whole steps first: a pocket board would round the product of a broken number,
-- and the same chance would sometimes give the next number there.
local STEPS = 32768

function plain.between(random, low, high)
  local step = math.min(math.floor(random() * STEPS), STEPS - 1)
  local span = high - low + 1
  local rest = span % STEPS -- in two parts, since step * span can be too large
  local part = step * rest
  return low + step * math.floor((span - rest) / STEPS) + math.floor((part - part % STEPS) / STEPS)
end

-- A random label. The letters that look like digits are left out.
local LETTERS = "abcdefghijkmnpqrstuvwxyz23456789"

function plain.label(random)
  local letters = {}
  for i = 1, 8 do
    local at = plain.between(random, 1, #LETTERS)
    letters[i] = string.sub(LETTERS, at, at)
  end
  return table.concat(letters)
end

-- Compares byte by byte. `<` on texts follows the language the device is set to.
function plain.before(a, b)
  for i = 1, math.min(#a, #b) do
    local x, y = string.byte(a, i), string.byte(b, i)
    if x ~= y then return x < y end
  end
  return #a < #b
end

-- The keys of a table in a fixed order; `pairs` has none.
function plain.keys(map)
  local list = {}
  for key in pairs(map) do list[#list + 1] = key end
  table.sort(list, plain.before)
  return list
end

return plain
