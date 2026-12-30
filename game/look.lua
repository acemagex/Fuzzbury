-- How everything looks: the pet in its room, buttons, cards, lines of text. It is made of the few things that every
-- platform can draw (`draw` in game/platform.lua). All sizes are art pixels.

return function(draw, art, signs)
  local look, view = {}, nil

  -- ---- The room and who is in it ----

  local function thing(name, coat, x, y)
    local drawing, path = art.drawing("things", name), "things/" .. name
    local one, number = drawing.ages.one, art.coat(drawing, coat)
    if one.shadow then draw.frame(path, "one", one.shadow, number, x, y) end
    draw.frame(path, "one", art.frame(one, 0), number, x, y)
  end

  function look.pet(looks, pose, x, y)
    local age = art.species(looks.species, looks.age)
    if not age then return end -- still on its way
    local path, coat = "species/" .. looks.species, art.coat(art.drawing("species", looks.species), looks.coat)
    local held = pose.hold and art.moment(age, pose.hold)
    local move = pose.drawing == age and pose.move or nil -- while it turns young, the other one is shown too
    if age.shadow then draw.frame(path, looks.age, age.shadow, coat, x, y + pose.ground - pose.y) end
    draw.frame(path, looks.age, art.frame(age, pose.tick, held or move, not held and pose.move_tick or nil), coat, x, y)
    if pose.sign then look.sign(pose.sign, x + 14, y - age.h - 1 - math.floor(math.min(pose.sign_at, 1) * 4), "stand") end
  end

  -- The part of a room that the view shows, with what stands in it: { x, y, draw(x, y) }, x and y in the room.
  function look.room(name, standing)
    local window, room = view.window, art.room(name)
    local dx, dy = window.x - window.from_x, window.y - window.from_y
    draw.window(window.x, window.y, window.w, window.h)
    draw.frame("rooms/" .. name, "one", art.frame(art.drawing("rooms", name).ages.one, 0), 1, dx, dy)

    local furthest, front = math.huge, {}
    for i, one in ipairs(standing) do
      furthest = math.min(furthest, one.y)
      front[i] = { y = one.y, order = 1000 + i, draw = function() one.draw(one.x + dx, one.y + dy) end }
    end
    -- In the order of the room, except for what stands on the floor in front of somebody.
    for i, one in ipairs(room.things) do
      local function show() thing(one.name, one.coat, one.x + dx, one.y + dy) end
      if one.y > furthest and art.drawing("things", one.name).place == "floor" then
        front[#front + 1] = { y = one.y, order = i, draw = show }
      else
        show()
      end
    end
    table.sort(front, function(a, b)
      if a.y ~= b.y then return a.y < b.y end
      return a.order < b.order
    end)
    for _, one in ipairs(front) do one.draw() end
    draw.window()
  end

  -- ---- Signs, areas and buttons ----

  -- x,y is the upper left corner, or with "stand" the middle of the lower edge.
  function look.sign(name, x, y, stand)
    local rows = signs[name] or error("content/signs.lua has no " .. tostring(name))
    if stand then x, y = x - math.floor(#rows[1] / 2), y - #rows end
    draw.sign(name, x, y)
  end

  look.fill = draw.fill

  -- A box with an edge and its corners taken off.
  local function box(inside, edge, x, y, w, h)
    draw.fill(edge, x + 1, y, w - 2, h)
    draw.fill(edge, x, y + 1, w, h - 2)
    draw.fill(inside, x + 1, y + 1, w - 2, h - 2)
  end

  function look.focus(spot)
    if spot.id ~= look.focused then return end
    local x, y, w, h = spot.x, spot.y, spot.w, spot.h
    draw.fill("rose-", x, y, w, 2)
    draw.fill("rose-", x, y + h - 2, w, 2)
    draw.fill("rose-", x, y + 2, 2, h - 4)
    draw.fill("rose-", x + w - 2, y + 2, 2, h - 4)
  end

  -- `level` from 0 to 1 is how full a need is; below `low` it asks for care.
  function look.button(spot, label, level, low, sign)
    local down = spot.id == look.pressed and 1 or 0
    local x, y, w, h = spot.x, spot.y + down, spot.w, spot.h - down
    box(down == 1 and "butter" or "snow", "lilac-", x, y, w, h)
    if down == 0 then draw.fill("lilac", x + 1, y + h - 3, w - 2, 2) end
    local middle = y + math.floor(h / 2)
    if sign then look.sign(sign, x + math.floor(w / 2), middle + 3, "stand") end
    if level then
      local full = w - 8
      draw.fill("cream-", x + 4, y + h - 10, full, 4)
      draw.fill(level < low and "rose-" or "leaf-", x + 4, y + h - 10, math.max(1, math.floor(full * level + 0.5)), 4)
      middle = middle - 4
    end
    if label then
      local lines = look.lines(label, w - 2)
      for i, line in ipairs(lines) do
        look.text(line, x + math.floor(w / 2), middle - 5 + math.floor((i - 1 - (#lines - 1) / 2) * 9), "ink-", "center")
      end
    end
    look.focus(spot)
  end

  -- What the room leaves free.
  function look.bars()
    for _, bar in ipairs({ view.news, view.tools }) do draw.fill("cream", bar.x, bar.y, bar.w, bar.h) end
    local window = view.window
    if view.wide then
      draw.fill("cream-", window.x - 1, 0, 1, view.h)
      draw.fill("cream-", window.x + window.w, 0, 1, view.h)
    else
      draw.fill("cream-", 0, window.y - 1, view.w, 1)
      draw.fill("cream-", 0, window.y + window.h, view.w, 1)
    end
  end

  function look.card(stage) box("cream+", "cocoa", stage.x + 2, stage.y + 1, stage.w - 4, stage.h - 2) end

  -- A small board with some lines on it.
  function look.plate(lines, x, y, align)
    local w = 0
    for _, line in ipairs(lines) do w = math.max(w, look.width(line)) end
    w = w + 10
    local h = #lines * 10 + 5
    if align == "center" then x = x - math.floor(w / 2) end
    box("cream+", "cocoa-", x, y, w, h)
    for i, line in ipairs(lines) do look.text(line, x + math.floor(w / 2), y - 7 + i * 10, i == 1 and "ink-" or "ink", "center") end
  end

  function look.news(text)
    local stage = view.stage
    local lines = look.lines(text, stage.w - 20)
    look.plate(lines, stage.x + math.floor(stage.w / 2), stage.y + 32, "center") -- below the name of the pet
  end

  -- ---- Letters ----

  -- Our own letters have no capitals yet, so a text is shown in small ones. The save keeps every name as it was typed.
  function look.width(text) return draw.width(string.lower(text)) end

  -- y is the top of the letters; `align` says what x is: "left" (the usual), "center" or "right".
  -- `edge` puts a line of that colour around them, for texts on the room.
  function look.text(text, x, y, colour, align, edge)
    text = string.lower(text)
    if align then
      local w = draw.width(text)
      x = align == "center" and x - math.floor(w / 2) or x - w
    end
    if edge then
      for dx = -1, 1 do
        for dy = -1, 1 do draw.text(edge, text, x + dx, y + dy) end
      end
    end
    draw.text(colour, text, x, y)
  end

  -- A text in lines of at most `most` pixels.
  function look.lines(text, most)
    local lines, line = {}, nil
    for word in string.gmatch(text, "[^ ]+") do
      local longer = line and line .. " " .. word or word
      if line and look.width(longer) > most then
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

  -- `pressed` and `focused` are the ids of the spots under the finger and of the keyboard's.
  function look.begin(new_view, pressed, focused)
    view, look.pressed, look.focused = new_view, pressed, focused
    draw.begin("cream", view.left, view.top, view.scale)
  end

  look.finish = draw.finish

  return look
end
