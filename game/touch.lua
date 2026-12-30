-- One finger, the mouse and the keyboard: all three end at a screen's spots.
--
-- A spot is { id, x, y, w, h, act }, in art pixels, and may have `rub`: called while a finger strokes it.
-- Thumbs are wide and slip: the nearest spot counts, and a finger may leave it a little before it lifts.

local NEAR, SLIP = 8, 14 -- how far beside a spot still counts, when it is pressed and when it is let go
local RUB = 40 -- how long a stroke is

local DIRECTIONS = { left = { -1, 0 }, right = { 1, 0 }, up = { 0, -1 }, down = { 0, 1 } }
local PRESSES = { ["return"] = true, kpenter = true, space = true }

return function(get_spots)
  local touch = { down = nil, focus = nil } -- ids of the spot under the finger, and of the keyboard's

  local function distance(spot, x, y)
    local dx = math.max(spot.x - x, 0, x - spot.x - spot.w)
    local dy = math.max(spot.y - y, 0, y - spot.y - spot.h)
    return math.max(dx, dy)
  end

  -- What lies on top comes last in a screen's list, so it is asked first.
  local function under(x, y)
    local spots, best, least = get_spots(), nil, NEAR
    for i = #spots, 1, -1 do
      local far = distance(spots[i], x, y)
      if far <= 0 then return spots[i] end
      if far < least then best, least = spots[i], far end
    end
    return best
  end

  local function named(id)
    if not id then return nil end
    for _, spot in ipairs(get_spots()) do
      if spot.id == id then return spot end
    end
  end

  function touch.press(x, y)
    touch.focus = nil
    local spot = under(x, y)
    touch.down = spot and spot.id
    touch.x, touch.y, touch.way, touch.rubbed = x, y, 0, false
    return touch.down ~= nil
  end

  function touch.move(x, y)
    local spot = named(touch.down)
    if not spot then return end
    touch.way = touch.way + math.abs(x - touch.x) + math.abs(y - touch.y)
    touch.x, touch.y = x, y
    if spot.rub and touch.way >= RUB and distance(spot, x, y) <= SLIP then
      touch.way, touch.rubbed = 0, true
      spot.rub()
    end
  end

  function touch.release(x, y)
    local spot = named(touch.down)
    touch.down = nil
    if spot and not touch.rubbed and distance(spot, x, y) <= SLIP then spot.act() end
  end

  function touch.cancel() touch.down = nil end

  -- Gives true when the key was for a spot.
  function touch.key(key)
    local spots, way = get_spots(), DIRECTIONS[key]
    local from = named(touch.focus)
    if PRESSES[key] then
      if from then from.act() end
      return from ~= nil
    end
    if not way or #spots == 0 then return false end
    if not from then
      touch.focus = spots[1].id
      return true
    end
    -- The nearest one past the edge of this one. Past its middle isn't enough: from a wide button "right"
    -- would go up to a small one above it, and never to its neighbour. That only counts when nothing lies past the edge,
    -- as for a poop in front of the pet.
    local best, least
    for _, spot in ipairs(spots) do
      local dx = (spot.x + spot.w / 2) - (from.x + from.w / 2)
      local dy = (spot.y + spot.h / 2) - (from.y + from.h / 2)
      local ahead = dx * way[1] + dy * way[2]
      local aside = math.abs(dx * way[2]) + math.abs(dy * way[1])
      local past = ahead - math.abs((spot.w + from.w) / 2 * way[1] + (spot.h + from.h) / 2 * way[2]) >= -2
      local far = ahead + 2 * aside + (past and 0 or 10000)
      if spot.id ~= from.id and ahead > 0 and (past or ahead > aside) and (not best or far < least) then
        best, least = spot, far
      end
    end
    if best then touch.focus = best.id end
    return true
  end

  return touch
end
