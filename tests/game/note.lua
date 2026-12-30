-- Takes the place of what a platform draws with, and writes down what it is told: `draw` in game/platform.lua. What no
-- platform could draw is an error: a place between two pixels, a colour, a frame, a coat or a sign that doesn't exist.

return function(load, digits, write)
  local art, signs = load("game.pack")(load), load("content.signs")
  local draw, open, cut = {}, false, false

  local function note(what, ...)
    if not open then error(what .. " outside of a picture", 3) end
    local words = { what }
    for i = 1, select("#", ...) do
      local one = select(i, ...)
      if type(one) == "number" then
        if one ~= math.floor(one) then error("not a whole number: " .. tostring(one), 3) end
        one = digits(one)
      end
      words[i + 1] = one
    end
    write(table.concat(words, " "))
  end
  local function colour(name)
    art.colour(name)
    return name
  end

  function draw.begin(name, left, top, scale)
    if open then error("the last picture wasn't finished", 2) end
    open = true
    note("begin", colour(name), left, top, scale)
  end
  function draw.finish()
    if cut then error("the window is still there", 2) end
    note("finish")
    open = false
  end
  function draw.window(x, y, w, h)
    cut = x ~= nil
    if cut then note("window", x, y, w, h) else note("no window") end
  end
  function draw.frame(path, age, number, coat, x, y)
    local drawing = art.at(path)
    if not drawing.ages[age].frames[number] then error(path .. " has no frame " .. tostring(number), 2) end
    if not drawing.coats[coat] then error(path .. " has no coat " .. tostring(coat), 2) end
    note("frame", path, age, number, coat, x, y)
  end
  function draw.fill(name, x, y, w, h)
    if w < 0 or h < 0 then error("an area smaller than nothing", 2) end
    note("fill", colour(name), x, y, w, h)
  end
  function draw.text(name, text, x, y)
    if text ~= string.lower(text) then error("capitals in " .. text, 2) end
    note("text", colour(name), text, x, y)
  end
  function draw.width(text) return 5 * #string.gsub(text, "[\128-\191]", "") end
  function draw.sign(name, x, y)
    if not signs[name] then error("no sign " .. tostring(name), 2) end
    note("sign", name, x, y)
  end

  return draw
end
