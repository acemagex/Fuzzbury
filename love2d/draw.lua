-- Draws with LÖVE what game/platform.lua lists under `draw`. What a button or a room looks like stands in game/look.lua.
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

return function(load)
  local g = love.graphics
  local art = load("game.pack")(load)
  local draw, left, top, scale = {}, 0, 0, 1
  local shader = g.newShader(RECOLOUR)
  local pictures, coats, quads = {}, {}, {}

  local function colour(name)
    local c = art.colour(name)
    g.setColor(c[1] / 255, c[2] / 255, c[3] / 255)
  end

  -- ---- One picture ----

  function draw.begin(name, x, y, by)
    left, top, scale = x, y, by
    local c = art.colour(name)
    g.clear(c[1] / 255, c[2] / 255, c[3] / 255)
    g.push()
    g.translate(left, top)
    g.scale(scale)
  end

  function draw.finish() g.pop() end

  function draw.window(x, y, w, h)
    if not x then return g.setScissor() end
    g.setScissor(left + x * scale, top + y * scale, w * scale, h * scale)
  end

  -- ---- Drawings from the pack ----

  local function picture(path)
    if not pictures[path] then
      pictures[path] = g.newImage("art/" .. path)
      pictures[path]:setFilter("nearest", "nearest")
    end
    return pictures[path]
  end

  local function colours_of(coat)
    if not coats[coat] then
      local data = love.image.newImageData(64, 1)
      for i, each in ipairs(coat) do
        local c = art.index.colours[each]
        data:setPixel(i, 0, c[1] / 255, c[2] / 255, c[3] / 255, c[4] / 255)
      end
      coats[coat] = g.newImage(data)
      coats[coat]:setFilter("nearest", "nearest")
    end
    return coats[coat]
  end

  function draw.frame(path, age, number, coat, x, y)
    local drawing = art.at(path)
    local one = drawing.ages[age]
    local image, frame = picture(one.picture), one.frames[number]
    if not quads[frame] then
      quads[frame] = g.newQuad(frame[1], frame[2], frame[3], frame[4], image:getDimensions())
    end
    g.setColor(1, 1, 1)
    g.setShader(shader)
    shader:send("coat", colours_of(drawing.coats[coat]))
    g.draw(image, quads[frame], x - frame[5], y - frame[6])
    g.setShader()
  end

  function draw.fill(name, x, y, w, h)
    colour(name)
    g.rectangle("fill", x, y, w, h)
  end

  local index = art.index.letters
  local font = g.newImageFont("art/" .. index.picture, index.letters, index.gap)
  font:setFilter("nearest", "nearest")
  function draw.text(name, text, x, y)
    colour(name)
    g.setFont(font)
    g.print(text, x, y)
  end

  return draw
end
