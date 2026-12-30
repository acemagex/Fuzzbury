-- Looks at every text that is drawn. It has to lie whole on what was painted last beneath its middle, such as a button
-- or a bar, and never on another text. A word that is too long for its place is an error, in any language.
--
-- `draw` is the one of a platform, or a stand-in for it. Gives one that hands everything on, and `see(view)`, which has
-- to be told app.view before each picture.

local HIGH, BODY = 9, 7 -- rows of a letter, and those above the line it stands on

return function(draw, letters)
  local view, areas, texts = nil, {}, {}
  local looks = {}
  for name, one in pairs(draw) do looks[name] = one end

  local function overlap(a, b) return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h end
  local function where(what) return string.format("%d,%d, %d wide", what.x, what.y, what.w) end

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
    for _, other in ipairs(texts) do
      if other.text ~= text and overlap(one, other) then -- the same text again is its edge
        error('"' .. text .. '" at ' .. where(one) .. ', lies on "' .. other.text .. '" at ' .. where(other), 2)
      end
    end
    texts[#texts + 1] = one
    draw.text(colour, text, x, y)
  end

  return looks, function(now) view = now end
end
