-- Looks at every text that is drawn. It has to lie whole on what was painted last beneath its middle, such as a button
-- or a bar, and never on another text. A word that is too long for its place is an error, in any language.
--
-- On a screen with a `shape` (game/layout.lua) nothing to read or to touch may lie where a round corner cuts the picture
-- off, and a button is as wide as a finger and at least half as high.
--
-- `draw` is the one of a platform, or a stand-in for it. Gives one that hands everything on, and `see(app, screen)`, to be
-- called before each picture; the screen is { w, h, shape } in real pixels.

local HIGH, BODY = 9, 7 -- rows of a letter, and those above the line it stands on
local THINGS = { pet = true, poop = true, radio = true } -- what one touches that is no button

return function(draw, letters)
  local view, screen, areas, texts = nil, nil, {}, {}
  local looks = {}
  for name, one in pairs(draw) do looks[name] = one end

  local function overlap(a, b) return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h end
  local function where(what) return string.format("%d,%d, %d wide", what.x, what.y, what.w) end

  -- Whether all of a box can be seen. The layout has a calculation of its own; this one is in real pixels and exact.
  local function seen(x, y, w, h)
    local round, scale = screen.shape.corner or 0, view.scale
    local left, top = view.left + x * scale, view.top + y * scale
    local right, low = left + w * scale, top + h * scale
    local dx = math.max(0, round - left, right - screen.w + round) -- how far it reaches past the middle of a corner's circle
    local dy = math.max(0, round - top, low - screen.h + round)
    return left >= 0 and top >= 0 and right <= screen.w and low <= screen.h and dx * dx + dy * dy <= round * round
  end

  local function touchable(spot)
    local what = "the button " .. spot.id .. " at " .. where(spot) .. ", " .. spot.h .. " high"
    if not seen(spot.x, spot.y, spot.w, spot.h) then error(what .. ", can't be seen whole", 0) end
    if THINGS[string.match(spot.id, "^%a+")] then return end
    if spot.w * view.scale < screen.shape.finger then error(what .. ", is narrower than a finger", 0) end
    if spot.h * view.scale < screen.shape.finger / 2 then error(what .. ", is too low for a finger", 0) end
  end

  function looks.begin(...)
    areas, texts = { { x = 0, y = 0, w = view.w, h = view.h } }, {}
    draw.begin(...)
  end

  function looks.fill(colour, x, y, w, h)
    local area = { x = x, y = y, w = w, h = h }
    areas[#areas + 1] = area
    for i = #texts, 1, -1 do -- what is painted over can't be read any more
      if overlap(area, texts[i]) then table.remove(texts, i) end
    end
    draw.fill(colour, x, y, w, h)
  end

  function looks.text(colour, text, x, y)
    local _, w = letters.fit(text)
    local one = { x = x, y = y, w = math.max(1, w - 1), h = HIGH, text = text } -- without the last letter's gap
    local mx, my, on = x + one.w / 2, y + BODY / 2, nil
    for i = #areas, 1, -1 do
      local a = areas[i]
      if mx >= a.x and mx < a.x + a.w and my >= a.y and my < a.y + a.h then
        on = a
        break
      end
    end
    if not on or x < on.x or x + one.w > on.x + on.w or y < on.y or y + BODY > on.y + on.h then
      error('"' .. text .. '" at ' .. where(one) .. ", is too long for its place at " .. (on and where(on) .. ", " .. on.h .. " high" or "nowhere"), 2)
    end
    if screen.shape and not seen(x, y, one.w, BODY) then error('"' .. text .. '" at ' .. where(one) .. ", can't be seen whole", 2) end
    for _, other in ipairs(texts) do
      if other.text ~= text and overlap(one, other) then -- the same text again is its edge
        error('"' .. text .. '" at ' .. where(one) .. ', lies on "' .. other.text .. '" at ' .. where(other), 2)
      end
    end
    texts[#texts + 1] = one
    draw.text(colour, text, x, y)
  end

  return looks, function(app, on)
    view, screen = app.view, on
    if screen.shape then
      for _, spot in ipairs(app.screen.spots()) do touchable(spot) end
    end
  end
end
