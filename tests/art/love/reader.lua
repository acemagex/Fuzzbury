-- Reads the packed art in LÖVE. Its form: art/README.md, "The pack".
-- It depends on that form and on no drawing, so game/ can take it over as it is.
-- `load(name)` gives a table of the pack, `picture(name)` a picture's ImageData; the two may read from anywhere.

return function(load, picture)
  local reader = { pack = load("pack.lua") }
  assert(reader.pack.form == 1, "this pack has another form")

  -- Which stretch of a movement it is after so many ticks, or nil when it is over.
  local function stretch(steps, tick)
    for i = 1, #steps do
      tick = tick - steps[i][1]
      if tick < 0 then return i end
    end
  end

  -- The frame that shows now. `tick` counts all the time, `since` from the start of the moment.
  function reader.frame(age, tick, moment, since)
    local breath = stretch(age.breath, tick % age.breath.length)
    local step = moment and stretch(moment, since)
    if step then return moment[step][breath + 1] end
    return age.breath[breath][2]
  end

  -- A coat as a picture one pixel high: pixel n is what the number n looks like, and 0 is empty.
  function reader.colours(coat)
    local data = love.image.newImageData(#coat + 1, 1)
    for i, n in ipairs(coat) do
      local c = reader.pack.colours[n]
      data:setPixel(i, 0, c[1] / 255, c[2] / 255, c[3] / 255, c[4] / 255)
    end
    return data
  end

  -- From here on it needs a window.
  local SHADER = [[
    uniform Image colours;
    uniform float count;
    vec4 effect(vec4 tint, Image numbers, vec2 at, vec2 screen) {
      float value = floor(Texel(numbers, at).r * 255.0 + 0.5);
      return Texel(colours, vec2((value + 0.5) / count, 0.5)) * tint;
    }
  ]]
  local shader

  -- Everything of one drawing that has to be on the graphics card, for one age and one coat.
  function reader.open(folder, name, age_name, coat_name)
    local record = load(folder .. "/" .. name .. ".lua")
    local age = record.ages[age_name or "one"]
    local coat = record.coats[1]
    for _, c in ipairs(record.coats) do if c.name == coat_name then coat = c end end
    local it = { record = record, age = age, count = #coat + 1, quads = {} }
    it.colours = love.graphics.newImage(reader.colours(coat))
    it.colours:setFilter("nearest", "nearest")
    it.numbers = love.graphics.newImage(picture(age.picture))
    it.numbers:setFilter("nearest", "nearest")
    for i, f in ipairs(age.frames) do
      it.quads[i] = love.graphics.newQuad(f[1], f[2], f[3], f[4], it.numbers:getDimensions())
    end
    return it
  end

  -- x is its middle and y the ground it stands on; for a room, its upper left corner.
  function reader.draw(it, frame, x, y, flip)
    shader = shader or love.graphics.newShader(SHADER)
    local f = it.age.frames[frame]
    love.graphics.setShader(shader)
    shader:send("colours", it.colours)
    shader:send("count", it.count)
    love.graphics.draw(it.numbers, it.quads[frame], x, y, 0, flip and -1 or 1, 1, f[5], f[6])
    love.graphics.setShader()
  end

  function reader.font()
    local l = reader.pack.letters
    local font = love.graphics.newImageFont(picture(l.picture), l.letters, l.gap)
    font:setFilter("nearest", "nearest")
    return font
  end

  return reader
end
