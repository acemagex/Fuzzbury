-- Takes the place of love2d/paint.lua and writes down what it is told to draw. It knows only what paint.lua knows, and
-- a place between two pixels is an error.

return function(art, digits, write)
  local paint = {}

  local function whole(number)
    if type(number) ~= "number" or number ~= math.floor(number) then
      error("not a whole pixel: " .. tostring(number), 3)
    end
    return digits(number)
  end
  local function note(what, ...)
    local words = { what }
    for i = 1, select("#", ...) do
      local one = select(i, ...)
      words[i + 1] = type(one) == "number" and whole(one) or tostring(one)
    end
    write(table.concat(words, " "))
  end
  local function colour(name)
    art.colour(name)
    return name
  end

  function paint.width(text) return 5 * #string.gsub(text, "[\128-\191]", "") end
  function paint.lines(text, most)
    local lines, line = {}, nil
    for word in string.gmatch(text, "[^ ]+") do
      local longer = line and line .. " " .. word or word
      if line and paint.width(longer) > most then
        lines[#lines + 1], line = line, word
      else
        line = longer
      end
    end
    lines[#lines + 1] = line
    return lines
  end

  function paint.begin(view, pressed, focused)
    paint.focused = focused
    note("begin", view.scale, view.left, view.top, view.w, view.h, pressed or "-", focused or "-")
  end
  function paint.finish() note("finish") end

  function paint.pet(looks, pose, x, y)
    local age = art.species(looks.species, looks.age)
    if not age then return note("no pet yet") end
    local held = pose.hold and art.moment(age, pose.hold)
    local move = pose.drawing == age and pose.move or nil
    note("pet", looks.species, looks.age, looks.coat, art.frame(age, pose.tick, held or move, not held and pose.move_tick or nil),
      x, y, pose.ground, pose.sign or "-", pose.sign and math.floor(math.min(pose.sign_at, 1) * 4) or 0)
  end
  function paint.room(name, standing)
    note("room", name)
    for _, one in ipairs(standing) do
      note("in it", one.x, one.y)
      one.draw(one.x, one.y)
    end
  end
  function paint.bars() note("bars") end
  function paint.card(stage) note("card", stage.x, stage.y, stage.w, stage.h) end
  function paint.plate(lines, x, y, align) note("plate", table.concat(lines, "/"), x, y, align or "left") end
  function paint.news(text) note("news", text) end
  function paint.sign(name, x, y, stand) note("sign", name, x, y, stand or "-") end
  function paint.fill(name, x, y, w, h) note("fill", colour(name), x, y, w, h) end
  function paint.focus(spot) if spot.id == paint.focused then note("focus", spot.id) end end
  function paint.button(spot, label, level, low, sign)
    note("button", spot.id, spot.x, spot.y, spot.w, spot.h, label or "-", sign or "-",
      level and math.floor((spot.w - 8) * level + 0.5) or "-", level and tostring(level < low) or "-")
    paint.focus(spot)
  end
  function paint.text(text, x, y, name, align, edge)
    note("text", text, x, y, colour(name), align or "left", edge and colour(edge) or "-")
  end

  return paint
end
