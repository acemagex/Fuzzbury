-- Where everything goes, on any screen. Counted in art pixels, which are enlarged by a whole number.
--
-- The middle of the room, the stage, can always be seen whole. An upright screen has a bar above and the
-- buttons below, a wide one has them at the sides; they take whatever the room leaves free. So a card
-- of the stage's size fits everywhere, and a notch only ever covers a bar.
--
-- On a screen so small that these buttons are too narrow for a finger, the room fills all of it, whatever its shape. News
-- and buttons lie on the room, no more than two or three in a row, and a card is as large as the screen.

local SIDE, TOP, BOTTOM = 40, 24, 48 -- the least the bars need
local BUTTON = 36
-- On a small screen: as much is shown at least, what stays free at the edge and between buttons, and above all rows.
local LEAST, EDGE, GAP, TITLE = 180, 3, 4, 24

local function middle(from, length, size) return from + math.floor((length - size) / 2) end
local function between(low, value, high) return math.max(low, math.min(high, value)) end

-- The view of a small screen. Beside what every view has, it can tell what fits where:
--
-- across(y, high)        where the widest box between these heights begins, and how wide it is
-- fit(wide, high, y)     how far down such a box has to go, from y on, so that no corner cuts it
-- sees(x, y, w, h)       whether all of this box can be seen
-- rows(count, most, to)  rows for buttons, down to `to` or as low as two fingers fit side by side; each is `most` high if
--                        there is room for all of them, with a line of text above
-- row                    the last one, if it is only as high as it has to be
-- split(row, first)      a row in two: equal ones, or the first one as wide as that
local function small(room, safe, shape)
  local stage, scale = room.middle, math.max(1, math.floor(math.min(safe.w, safe.h) / LEAST))
  local w, h = math.ceil(safe.w / scale), math.ceil(safe.h / scale)
  local finger, corner = math.ceil(shape.finger / scale), math.ceil((shape.corner or 0) / scale)
  local view = {
    small = true, scale = scale, w = w, h = h, finger = finger,
    left = safe.x + math.floor((safe.w - w * scale) / 2),
    top = safe.y + math.floor((safe.h - h * scale) / 2),
  }

  -- How far the round corners reach into this row.
  local function cut(y)
    local up = corner - math.min(y, h - y)
    return up <= 0 and 0 or corner - math.floor(math.sqrt(math.max(0, corner * corner - up * up)))
  end
  function view.across(y, high)
    local x = math.max(cut(y), cut(y + high)) + EDGE
    return x, w - 2 * x
  end
  local function room_at(y, high)
    local _, wide = view.across(y, high)
    return wide
  end
  function view.fit(wide, high, y)
    while y < h / 2 and room_at(y, high) < wide do y = y + 1 end
    return y
  end
  function view.sees(x, y, wide, high)
    if y < 0 or y + high > h then return false end
    local from, all = view.across(y, high)
    return x >= from and x + wide <= from + all
  end

  local lowest = h - EDGE
  while lowest > h / 2 and room_at(lowest, 0) < 2 * finger + GAP do lowest = lowest - 1 end
  function view.rows(count, most, to)
    local low = to or lowest
    local high = math.min(most, math.floor((low - TITLE + GAP) / count) - GAP)
    local rows = {}
    for i = 1, count do
      local y = low - (count - i + 1) * (high + GAP) + GAP
      local x, wide = view.across(y, high)
      rows[i] = { x = x, y = y, w = wide, h = high }
    end
    return rows
  end
  function view.split(row, first)
    first = first or math.floor((row.w - GAP) / 2)
    return { x = row.x, y = row.y, w = first, h = row.h },
      { x = row.x + first + GAP, y = row.y, w = row.w - first - GAP, h = row.h }
  end

  -- The stage ends where the buttons begin, so the pet never walks behind them.
  local least = math.ceil(finger / 2) + 1
  view.row = view.rows(1, math.max(34, least))[1]
  local window = { w = math.min(room.w, w), h = math.min(room.h, h) }
  window.x, window.y = middle(0, w, window.w), middle(0, h, window.h)
  window.from_x = between(0, stage.x - math.floor((window.w - stage.w) / 2), room.w - window.w)
  window.from_y = between(0, stage.y + stage.h + 2 - (view.row.y - window.y), room.h - window.h)
  view.window = window
  view.stage = { x = window.x + stage.x - window.from_x, y = window.y + stage.y - window.from_y, w = stage.w, h = stage.h }
  view.plates = view.fit(132, 25, EDGE + 1) -- where the pet's name stands; wide enough for most, so that it seldom moves

  local two = view.rows(2, math.max(30, least))
  view.buttons = {}
  view.buttons[1], view.buttons[2] = view.split(two[1])
  view.buttons[3], view.buttons[4] = view.split(two[2])
  return view
end

-- `room` is { w, h, middle = { x, y, w, h } }. `width` and `height` are real pixels, and `safe` is
-- the part of them without notches, if that is smaller. `shape` is there if the platform knows more about its screen:
-- { finger, corner }, both in real pixels: how many of them 9 millimetres are, and the radius of round corners, which is
-- half of the width if all of the screen is round.
return function(room, width, height, safe, shape)
  local stage = room.middle
  safe = safe or { x = 0, y = 0, w = width, h = height }
  local upright = math.floor(math.min(safe.w / stage.w, safe.h / (TOP + stage.h + BOTTOM)))
  local sideways = math.floor(math.min(safe.w / (SIDE + stage.w + SIDE), safe.h / stage.h))
  local wide = sideways > upright or sideways == upright and safe.w > safe.h
  local scale = math.max(1, wide and sideways or upright)
  if shape and shape.finger > BUTTON * scale then return small(room, safe, shape) end

  -- The last pixel may stick out a little, so that nothing is left free at the edge.
  local w, h = math.ceil(safe.w / scale), math.ceil(safe.h / scale)
  local view = {
    scale = scale, wide = wide, w = w, h = h,
    left = safe.x + math.floor((safe.w - w * scale) / 2),
    top = safe.y + math.floor((safe.h - h * scale) / 2),
  }

  local window, news, tools = {}, {}, {} -- the window into the room, the bar with the news, the buttons
  if wide then
    window.w, window.h = math.min(room.w, w - 2 * SIDE), math.min(room.h, h)
    window.x, window.y = middle(0, w, window.w), middle(0, h, window.h)
    news.x, news.y, news.w, news.h = 0, 0, window.x, h
    tools.x, tools.y, tools.w, tools.h = window.x + window.w, 0, w - window.x - window.w, h
  else
    window.w, window.h = math.min(room.w, w), math.min(room.h, h - TOP - BOTTOM)
    window.x = middle(0, w, window.w)
    window.y = TOP + math.floor((h - TOP - BOTTOM - window.h) / 3)
    news.x, news.y, news.w, news.h = 0, 0, w, window.y
    tools.x, tools.y, tools.w, tools.h = 0, window.y + window.h, w, h - window.y - window.h
  end
  -- Which part of the room it shows: the stage in the middle, as far as there is more room.
  window.from_x = between(0, stage.x - math.floor((window.w - stage.w) / 2), room.w - window.w)
  window.from_y = between(0, stage.y - math.floor((window.h - stage.h) / 2), room.h - window.h)
  view.window, view.news, view.tools = window, news, tools
  view.stage = {
    x = window.x + stage.x - window.from_x, y = window.y + stage.y - window.from_y, w = stage.w, h = stage.h,
  }

  view.buttons = {}
  local along = wide and tools.h or math.min(tools.w, 220)
  local gap = between(1, math.floor((along - 4 * BUTTON) / 5), 10)
  local start = math.floor((along - 4 * BUTTON - 3 * gap) / 2)
  for i = 1, 4 do
    local at = start + (i - 1) * (BUTTON + gap)
    if wide then
      view.buttons[i] = { x = middle(tools.x, tools.w, BUTTON), y = tools.y + at, w = BUTTON, h = BUTTON }
    else
      view.buttons[i] = {
        x = middle(tools.x, tools.w, along) + at, y = middle(tools.y, tools.h, BUTTON), w = BUTTON, h = BUTTON,
      }
    end
  end
  return view
end
