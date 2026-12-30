-- Where everything goes, on any screen. Counted in art pixels, which are enlarged by a whole number.
--
-- The middle of the room, the stage, can always be seen whole. An upright screen has a bar above and the
-- buttons below, a wide one has them at the sides; they take whatever the room leaves free. So a card
-- of the stage's size fits everywhere, and a notch only ever covers a bar.

local SIDE, TOP, BOTTOM = 40, 24, 48 -- the least the bars need
local BUTTON = 36

local function middle(from, length, size) return from + math.floor((length - size) / 2) end
local function between(low, value, high) return math.max(low, math.min(high, value)) end

-- `room` is { w, h, middle = { x, y, w, h } }. `width` and `height` are real pixels, and `safe` is
-- the part of them without notches, if that is smaller.
return function(room, width, height, safe)
  local stage = room.middle
  safe = safe or { x = 0, y = 0, w = width, h = height }
  local upright = math.floor(math.min(safe.w / stage.w, safe.h / (TOP + stage.h + BOTTOM)))
  local sideways = math.floor(math.min(safe.w / (SIDE + stage.w + SIDE), safe.h / stage.h))
  local wide = sideways > upright or sideways == upright and safe.w > safe.h
  local scale = math.max(1, wide and sideways or upright)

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
