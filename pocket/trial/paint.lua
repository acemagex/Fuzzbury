-- A trial's copy of game/paint.lua, for issue 68: the same looks, with the plain functions of a platform below
-- instead of LÖVE. What it asks of the platform is all that a board would have to paint:
--
--   open(folder, name, age)           something to paint frames from
--   frame(from, coat, number, x, y)   one frame of the packed art, standing at x,y
--   fill(colour, x, y, w, h)          an area
--   picture(pixels, w, h, x, y)       a sign: one byte for each pixel, 0 is empty
--   text(text, x, y, colour)          one line, and width(text)
--   clip(x, y, w, h)                  nothing outside of it; without numbers it ends
--   start(w, h), finish()             one picture
--
-- A colour is its number in the palette, from 1 on.

return function(art, signs, platform)
  local paint, view = {}, nil

  local TONES = { ["*"] = 0, ["-"] = 1, [""] = 2, ["+"] = 3 }
  local function colour(name)
    local family, mark = string.match(name, "^(%a+)([*+-]?)$")
    return art.index.families[family] + TONES[mark]
  end

  -- ---- Drawings from the pack ----

  local opened = {}
  local function show(folder, name, drawing, age_name, coat, number, x, y)
    local age = drawing.ages[age_name]
    if not opened[age] then opened[age] = platform.open(folder, name, age_name) end
    local worn = 1
    for i, each in ipairs(drawing.coats) do
      if each.name == coat then worn = i end
    end
    platform.frame(opened[age], worn, number, x, y)
  end

  local function thing(name, coat, x, y)
    local drawing = art.drawing("things", name)
    local one = drawing.ages.one
    if one.shadow then show("things", name, drawing, "one", coat, one.shadow, x, y) end
    show("things", name, drawing, "one", coat, art.frame(one, 0), x, y)
  end

  function paint.pet(looks, pose, x, y)
    local age = art.species(looks.species, looks.age)
    if not age then return end
    local drawing = art.drawing("species", looks.species)
    local held = pose.hold and art.moment(age, pose.hold)
    local move = pose.drawing == age and pose.move or nil
    if age.shadow then show("species", looks.species, drawing, looks.age, looks.coat, age.shadow, x, y + pose.ground - pose.y) end
    show("species", looks.species, drawing, looks.age, looks.coat,
      art.frame(age, pose.tick, held or move, not held and pose.move_tick or nil), x, y)
    if pose.sign then paint.sign(pose.sign, x + 14, y - age.h - 1 - math.floor(math.min(pose.sign_at, 1) * 4), "stand") end
  end

  function paint.room(name, standing)
    local window, room = view.window, art.room(name)
    local dx, dy = window.x - window.from_x, window.y - window.from_y
    platform.clip(window.x, window.y, window.w, window.h)
    local drawing = art.drawing("rooms", name)
    show("rooms", name, drawing, "one", nil, art.frame(drawing.ages.one, 0), dx, dy)

    local furthest, front = math.huge, {}
    for i, one in ipairs(standing) do
      furthest = math.min(furthest, one.y)
      front[i] = { y = one.y, order = 1000 + i, draw = function() one.draw(one.x + dx, one.y + dy) end }
    end
    for i, one in ipairs(room.things) do
      local function draw() thing(one.name, one.coat, one.x + dx, one.y + dy) end
      if one.y > furthest and art.drawing("things", one.name).place == "floor" then
        front[#front + 1] = { y = one.y, order = i, draw = draw }
      else
        draw()
      end
    end
    table.sort(front, function(a, b)
      if a.y ~= b.y then return a.y < b.y end
      return a.order < b.order
    end)
    for _, one in ipairs(front) do one.draw() end
    platform.clip()
  end

  -- ---- Signs, areas and buttons ----

  local drawn_signs = {}
  function paint.sign(name, x, y, stand)
    local sign = drawn_signs[name]
    if not sign then
      local rows = signs[name] or error("content/signs.lua has no " .. tostring(name))
      local bytes = {}
      for _, line in ipairs(rows) do
        for column = 1, #line do
          local worn = signs.letters[string.sub(line, column, column)]
          bytes[#bytes + 1] = string.char(worn and colour(worn) or 0)
        end
      end
      sign = { pixels = table.concat(bytes), w = #rows[1], h = #rows }
      drawn_signs[name] = sign
    end
    if stand then x, y = x - math.floor(sign.w / 2), y - sign.h end
    platform.picture(sign.pixels, sign.w, sign.h, x, y)
  end

  function paint.fill(name, x, y, w, h) platform.fill(colour(name), x, y, w, h) end

  local function box(inside, edge, x, y, w, h)
    paint.fill(edge, x + 1, y, w - 2, h)
    paint.fill(edge, x, y + 1, w, h - 2)
    paint.fill(inside, x + 1, y + 1, w - 2, h - 2)
  end

  function paint.focus(spot)
    if spot.id ~= paint.focused then return end
    local x, y, w, h = spot.x, spot.y, spot.w, spot.h
    paint.fill("rose-", x, y, w, 2)
    paint.fill("rose-", x, y + h - 2, w, 2)
    paint.fill("rose-", x, y + 2, 2, h - 4)
    paint.fill("rose-", x + w - 2, y + 2, 2, h - 4)
  end

  function paint.button(spot, label, level, low, sign)
    local down = spot.id == paint.pressed and 1 or 0
    local x, y, w, h = spot.x, spot.y + down, spot.w, spot.h - down
    box(down == 1 and "butter" or "snow", "lilac-", x, y, w, h)
    if down == 0 then paint.fill("lilac", x + 1, y + h - 3, w - 2, 2) end
    local middle = y + math.floor(h / 2)
    if sign then paint.sign(sign, x + math.floor(w / 2), middle + 3, "stand") end
    if level then
      local full = w - 8
      paint.fill("cream-", x + 4, y + h - 10, full, 4)
      paint.fill(level < low and "rose-" or "leaf-", x + 4, y + h - 10, math.max(1, math.floor(full * level + 0.5)), 4)
      middle = middle - 4
    end
    if label then
      local lines = paint.lines(label, w - 2)
      for i, line in ipairs(lines) do
        paint.text(line, x + math.floor(w / 2), middle - 5 + math.floor((i - 1 - (#lines - 1) / 2) * 9), "ink-", "center")
      end
    end
    paint.focus(spot)
  end

  function paint.bars()
    for _, bar in ipairs({ view.news, view.tools }) do paint.fill("cream", bar.x, bar.y, bar.w, bar.h) end
    local window = view.window
    if view.wide then
      paint.fill("cream-", window.x - 1, 0, 1, view.h)
      paint.fill("cream-", window.x + window.w, 0, 1, view.h)
    else
      paint.fill("cream-", 0, window.y - 1, view.w, 1)
      paint.fill("cream-", 0, window.y + window.h, view.w, 1)
    end
  end

  function paint.card(stage) box("cream+", "cocoa", stage.x + 2, stage.y + 1, stage.w - 4, stage.h - 2) end

  function paint.plate(lines, x, y, align)
    local w = 0
    for _, line in ipairs(lines) do w = math.max(w, paint.width(line)) end
    w = w + 10
    local h = #lines * 10 + 5
    if align == "center" then x = x - math.floor(w / 2) end
    box("cream+", "cocoa-", x, y, w, h)
    for i, line in ipairs(lines) do paint.text(line, x + math.floor(w / 2), y - 7 + i * 10, i == 1 and "ink-" or "ink", "center") end
  end

  function paint.news(text)
    local stage = view.stage
    local lines = paint.lines(text, stage.w - 20)
    paint.plate(lines, stage.x + math.floor(stage.w / 2), stage.y + 32, "center")
  end

  -- ---- Letters ----

  function paint.width(text) return platform.width(string.lower(text)) end

  function paint.text(text, x, y, name, align, edge)
    text = string.lower(tostring(text))
    if align then
      local w = platform.width(text)
      x = align == "center" and x - math.floor(w / 2) or x - w
    end
    if edge then
      local worn = colour(edge)
      for dx = -1, 1 do
        for dy = -1, 1 do platform.text(text, x + dx, y + dy, worn) end
      end
    end
    platform.text(text, x, y, colour(name))
  end

  function paint.lines(text, most)
    local lines, line = {}, nil
    for word in string.gmatch(text, "[^ ]+") do
      local longer = line and line .. " " .. word or word
      if line and paint.width(longer) > most then
        lines[#lines + 1] = line
        line = word
      else
        line = longer
      end
    end
    lines[#lines + 1] = line
    return lines
  end

  -- ---- One picture ----

  function paint.begin(new_view, pressed, focused)
    view, paint.pressed, paint.focused = new_view, pressed, focused
    platform.start(view.w, view.h)
    paint.fill("cream", 0, 0, view.w, view.h)
  end

  function paint.finish() platform.finish() end

  return paint
end
