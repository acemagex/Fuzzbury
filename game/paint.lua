-- Puts everything on the screen. All sizes are art pixels; `begin` enlarges them by the view's whole number.
--
-- The packed pictures hold no colours but numbers, and a coat says which colour each number is. The graphics
-- chip looks it up, so a new coat costs nothing. That works from OpenGL ES 2.0 on.

local RECOLOUR = [[
extern Image coat;
vec4 effect(vec4 tint, Image picture, vec2 at, vec2 screen) {
  float place = floor(Texel(picture, at).r * 255.0 + 0.5);
  return Texel(coat, vec2((place + 0.5) / 64.0, 0.5)) * tint;
}
]]
local LETTER = "[%z\1-\127\194-\244][\128-\191]*" -- one letter, however many bytes it takes

return function(art, signs)
  local g = love.graphics
  local paint, view = {}, nil
  local shader = g.newShader(RECOLOUR)
  local pictures, coats, quads = {}, {}, {}

  -- ---- Drawings from the pack ----

  local function picture(path)
    if not pictures[path] then
      pictures[path] = g.newImage("art/" .. path)
      pictures[path]:setFilter("nearest", "nearest")
    end
    return pictures[path]
  end

  local function coat_of(drawing, name)
    local coat = drawing.coats[1]
    for _, each in ipairs(drawing.coats) do
      if each.name == name then coat = each end
    end
    if not coats[coat] then
      local data = love.image.newImageData(64, 1)
      for i, colour in ipairs(coat) do
        local c = art.index.colours[colour]
        data:setPixel(i, 0, c[1] / 255, c[2] / 255, c[3] / 255, c[4] / 255)
      end
      coats[coat] = g.newImage(data)
      coats[coat]:setFilter("nearest", "nearest")
    end
    return coats[coat]
  end

  -- Frame `number` of a drawing, standing at x,y.
  local function show(drawing, age, coat, number, x, y)
    local image, frame = picture(age.picture), age.frames[number]
    if not quads[frame] then
      quads[frame] = g.newQuad(frame[1], frame[2], frame[3], frame[4], image:getDimensions())
    end
    g.setColor(1, 1, 1)
    g.setShader(shader)
    shader:send("coat", coat_of(drawing, coat))
    g.draw(image, quads[frame], x - frame[5], y - frame[6])
    g.setShader()
  end

  local function thing(name, coat, x, y)
    local drawing = art.drawing("things", name)
    local one = drawing.ages.one
    if one.shadow then show(drawing, one, coat, one.shadow, x, y) end
    show(drawing, one, coat, art.frame(one, 0), x, y)
  end

  function paint.pet(looks, pose, x, y)
    local age = art.species(looks.species, looks.age)
    if not age then return end -- still on its way
    local drawing = art.drawing("species", looks.species)
    local held = pose.hold and art.moment(age, pose.hold)
    local move = pose.drawing == age and pose.move or nil -- while it turns young, the other one is shown too
    if age.shadow then show(drawing, age, looks.coat, age.shadow, x, y + pose.ground - pose.y) end
    show(drawing, age, looks.coat, art.frame(age, pose.tick, held or move, not held and pose.move_tick or nil), x, y)
    if pose.sign then paint.sign(pose.sign, x + 14, y - age.h - 1 - math.floor(math.min(pose.sign_at, 1) * 4), "stand") end
  end

  -- The part of a room that the view shows, with what stands in it: { x, y, draw(x, y) }, x and y in the room.
  function paint.room(name, standing)
    local window, room = view.window, art.room(name)
    local dx, dy = window.x - window.from_x, window.y - window.from_y
    g.setScissor(view.left + window.x * view.scale, view.top + window.y * view.scale,
      window.w * view.scale, window.h * view.scale)
    local drawing = art.drawing("rooms", name)
    show(drawing, drawing.ages.one, nil, art.frame(drawing.ages.one, 0), dx, dy)

    local furthest, front = math.huge, {}
    for i, one in ipairs(standing) do
      furthest = math.min(furthest, one.y)
      front[i] = { y = one.y, order = 1000 + i, draw = function() one.draw(one.x + dx, one.y + dy) end }
    end
    -- In the order of the room, except for what stands on the floor in front of somebody.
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
    g.setScissor()
  end

  -- ---- Signs, areas and buttons ----

  local drawn_signs = {}
  -- x,y is the upper left corner, or with "stand" the middle of the lower edge.
  function paint.sign(name, x, y, stand)
    local image = drawn_signs[name]
    if not image then
      local rows = signs[name] or error("content/signs.lua has no " .. tostring(name))
      local data = love.image.newImageData(#rows[1], #rows)
      for row, line in ipairs(rows) do
        for column = 1, #line do
          local colour = signs.letters[string.sub(line, column, column)]
          if colour then
            local c = art.colour(colour)
            data:setPixel(column - 1, row - 1, c[1] / 255, c[2] / 255, c[3] / 255, 1)
          end
        end
      end
      image = g.newImage(data)
      image:setFilter("nearest", "nearest")
      drawn_signs[name] = image
    end
    if stand then x, y = x - math.floor(image:getWidth() / 2), y - image:getHeight() end
    g.setColor(1, 1, 1)
    g.draw(image, x, y)
  end

  local function colour(name)
    local c = art.colour(name)
    g.setColor(c[1] / 255, c[2] / 255, c[3] / 255)
  end

  function paint.fill(name, x, y, w, h)
    colour(name)
    g.rectangle("fill", x, y, w, h)
  end

  -- A box with an edge and its corners taken off.
  local function box(inside, edge, x, y, w, h)
    paint.fill(edge, x + 1, y, w - 2, h)
    paint.fill(edge, x, y + 1, w, h - 2)
    paint.fill(inside, x + 1, y + 1, w - 2, h - 2)
  end

  function paint.focus(spot)
    if spot.id ~= paint.focused then return end
    colour("rose-")
    g.setLineStyle("rough")
    g.setLineWidth(2)
    g.rectangle("line", spot.x + 1, spot.y + 1, spot.w - 2, spot.h - 2)
  end

  -- `level` from 0 to 1 is how full a need is; below `low` it asks for care.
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

  -- What the room leaves free.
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

  -- A small board with some lines on it.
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
    paint.plate(lines, stage.x + math.floor(stage.w / 2), stage.y + 32, "center") -- below the name of the pet
  end

  -- ---- Letters ----

  -- Our own letters have no capitals yet, so a text is shown in small ones; one that is missing altogether
  -- comes from the font inside LÖVE. The save keeps every name as it was typed.
  local index = art.index.letters
  local ours = {}
  for letter in string.gmatch(index.letters, LETTER) do ours[letter] = true end
  local font = g.newImageFont("art/" .. index.picture, index.letters, index.gap)
  local spare = g.newFont(9, "mono")
  font:setFilter("nearest", "nearest")
  spare:setFilter("nearest", "nearest")
  local SPARE_BASE = math.floor(spare:getAscent() + 0.5)

  -- The text in pieces of one font each.
  local function pieces(text)
    local list, last = {}, nil
    for letter in string.gmatch(string.lower(text), LETTER) do
      local which = ours[letter] and font or spare
      if last and last.font == which then
        last.text = last.text .. letter
      else
        last = { font = which, text = letter }
        list[#list + 1] = last
      end
    end
    return list
  end

  function paint.width(text)
    local w = 0
    for _, piece in ipairs(pieces(text)) do w = w + piece.font:getWidth(piece.text) end
    return w
  end

  local function write(list, x, y)
    for _, piece in ipairs(list) do
      g.setFont(piece.font)
      g.print(piece.text, x, piece.font == font and y or y + index.base - SPARE_BASE)
      x = x + piece.font:getWidth(piece.text)
    end
  end

  -- y is the top of the letters; `align` says what x is: "left" (the usual), "center" or "right".
  -- `edge` puts a line of that colour around them, for texts on the room.
  function paint.text(text, x, y, name, align, edge)
    text = tostring(text)
    local list = pieces(text)
    if align then
      local w = paint.width(text)
      x = align == "center" and x - math.floor(w / 2) or x - w
    end
    if edge then
      colour(edge)
      for dx = -1, 1 do
        for dy = -1, 1 do write(list, x + dx, y + dy) end
      end
    end
    colour(name)
    write(list, x, y)
  end

  -- A text in lines of at most `most` pixels.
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

  -- `pressed` and `focused` are the ids of the spots under the finger and of the keyboard's.
  function paint.begin(new_view, pressed, focused)
    view, paint.pressed, paint.focused = new_view, pressed, focused
    local c = art.colour("cream")
    g.clear(c[1] / 255, c[2] / 255, c[3] / 255)
    g.push()
    g.translate(view.left, view.top)
    g.scale(view.scale)
  end

  function paint.finish() g.pop() end

  return paint
end
