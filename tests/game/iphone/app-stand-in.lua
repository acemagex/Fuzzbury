-- The game as on an iPhone, but without one: app-stand-in.js starts it in the place of main.lua. Everything that LÖVE would
-- know from the phone comes from here, in the way that LÖVE 11.5 tells it on iOS. Then the real love2d/main.lua runs.

local stand_ins = require("tests.stand_ins")

-- Points upright, pixels to a point, and what isn't free: above and below upright, at each side and below when held sideways.
local W, H, SHARP, TOP, LOW, SIDE, SIDE_LOW = string.match(os.getenv("STAND_IN"), "(%d+) (%d+) (%d+) (%d+) (%d+) (%d+) (%d+)")
W, H, SHARP, TOP, LOW, SIDE, SIDE_LOW = tonumber(W), tonumber(H), tonumber(SHARP), tonumber(TOP), tonumber(LOW), tonumber(SIDE), tonumber(SIDE_LOW)
local side, here = os.getenv("STAND_IN_HELD"), true
local function sideways() return side == "left" or side == "right" end

love.system.getOS = function() return "iOS" end
love.graphics = stand_ins.graphics()
function love.graphics.getDimensions()
  if sideways() then return H * SHARP, W * SHARP end
  return W * SHARP, H * SHARP
end
function love.graphics.getWidth() return (love.graphics.getDimensions()) end
function love.graphics.getHeight() return select(2, love.graphics.getDimensions()) end
function love.graphics.getRendererInfo() return "stand-in" end
function love.graphics.isActive() return here end
function love.graphics.origin() end
function love.graphics.present() end

-- In points: LÖVE 11.5 forgets the pixels here.
love.window = {
  getSafeArea = function()
    if sideways() then return SIDE, 0, H - 2 * SIDE, W - SIDE_LOW end
    return 0, TOP, W, H - TOP - LOW
  end,
  getNativeDPIScale = function() return SHARP end,
}

love.audio = stand_ins.audio()
function love.audio.pause() return {} end
function love.audio.play() end

-- The orders are lines in a file: tap 195.0 420.5, turn left, away, here. An iPhone's glass stays upright, so when the phone is
-- held sideways the tap comes as it lies on the upright one.
local file = io.open(os.getenv("STAND_IN_ORDERS"), "rb")
file:seek("end") -- the older ones were for the start before this one
local rest, events = "", {}
local function seen(x, y)
  if side == "left" then return y, W - x elseif side == "right" then return H - y, x elseif side == "down" then return W - x, H - y end
  return x, y
end
local orders = {
  tap = function(x, y)
    x, y = seen(tonumber(x), tonumber(y))
    events[#events + 1] = { "mousepressed", x * SHARP, y * SHARP, 1, true }
    events[#events + 1] = { "mousereleased", x * SHARP, y * SHARP, 1, true }
  end,
  turn = function(to)
    side = to
    events[#events + 1] = { "resize", love.graphics.getDimensions() }
  end,
  away = function() here = false; events[#events + 1] = { "focus", false } end,
  here = function() here = true; events[#events + 1] = { "focus", true } end,
}
love.event.pump = function()
  rest = rest .. (file:read("*a") or "")
  for line in string.gmatch(rest, "([^\n]*)\n") do
    local words = {}
    for word in string.gmatch(line, "%S+") do words[#words + 1] = word end
    orders[words[1]](words[2], words[3])
  end
  rest = string.match(rest, "[^\n]*$")
end
-- One event in each round, as fingers are slower than the game.
love.event.poll = function()
  local event = table.remove(events, 1)
  return function()
    local now = event
    event = nil
    if now then return unpack(now) end
  end
end
love.handlers = setmetatable({}, { __index = function(_, name) return function(...) if love[name] then love[name](...) end end end })

love.filesystem.setIdentity("fuzzbury")
love.filesystem.load("love2d/main.lua")()
