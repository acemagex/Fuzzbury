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
local LETTER = "[\1-\127\194-\244][\128-\191]*" -- one letter, however many bytes it takes

return function(load)
  local g = love.graphics
  local art, signs = load("game.pack")(load), load("content.signs")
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

  local drawn_signs = {}
  function draw.sign(name, x, y)
    local image = drawn_signs[name]
    if not image then
      local rows = signs[name]
      local data = love.image.newImageData(#rows[1], #rows)
      for row, line in ipairs(rows) do
        for column = 1, #line do
          local letter = signs.letters[string.sub(line, column, column)]
          if letter then
            local c = art.colour(letter)
            data:setPixel(column - 1, row - 1, c[1] / 255, c[2] / 255, c[3] / 255, 1)
          end
        end
      end
      image = g.newImage(data)
      image:setFilter("nearest", "nearest")
      drawn_signs[name] = image
    end
    g.setColor(1, 1, 1)
    g.draw(image, x, y)
  end

  -- ---- Letters. One that we haven't drawn comes from the font inside LÖVE. ----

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
    for letter in string.gmatch(text, LETTER) do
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

  function draw.width(text)
    local w = 0
    for _, piece in ipairs(pieces(text)) do w = w + piece.font:getWidth(piece.text) end
    return w
  end

  function draw.text(name, text, x, y)
    colour(name)
    for _, piece in ipairs(pieces(text)) do
      g.setFont(piece.font)
      g.print(piece.text, x, piece.font == font and y or y + index.base - SPARE_BASE)
      x = x + piece.font:getWidth(piece.text)
    end
  end

  return draw
end
