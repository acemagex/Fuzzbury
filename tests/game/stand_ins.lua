-- What takes the place of the screen and the speakers in the test. Both write down what they are told.
-- They know only what the game uses, and only what OpenGL ES 2.0 can do: anything else is an error.

local stand_ins = {}

local function strict(name, known)
  return setmetatable(known, { __index = function(_, key) error("the test's " .. name .. " has no " .. tostring(key), 2) end })
end

function stand_ins.graphics()
  local seen = { texts = {}, pictures = 0, deep = 0, areas = 0 }
  local function image(from)
    local data = type(from) == "string" and love.image.newImageData(from) or from
    local w, h = data:getDimensions()
    if w > 2048 or h > 2048 then error("too big for a small device: " .. tostring(from)) end
    return strict("image", {
      w = w, h = h, setFilter = function() end,
      getWidth = function() return w end, getHeight = function() return h end, getDimensions = function() return w, h end,
    })
  end
  local now
  local graphics = strict("love.graphics", {
    newImage = image,
    newShader = function(code)
      if not code:find("vec4 effect") then error("not a shader") end
      return strict("shader", { send = function(_, name, value) if name ~= "coat" or not value then error("unknown to the shader: " .. name) end end })
    end,
    newQuad = function(x, y, w, h, wide, high)
      if x < 0 or y < 0 or w < 1 or h < 1 or x + w > wide or y + h > high then error("a cut-out outside of its picture") end
      return { quad = true }
    end,
    newImageFont = function(path, letters)
      image(path)
      return strict("font", { setFilter = function() end, letters = letters })
    end,
    setFont = function(which) now = which end,
    print = function(text, x, y)
      for letter in text:gmatch(".[\128-\191]*") do
        if not now.letters:find(letter, 1, true) then error("our letters don't have: " .. text) end
      end
      seen.texts[#seen.texts + 1] = { text = text, x = x, y = y }
    end,
    draw = function(what, quad, x, y)
      if type(quad) == "number" then x, y = quad, x end
      if x ~= math.floor(x) or y ~= math.floor(y) then error("a picture between two pixels") end
      if not what then error("nothing to draw") end
      seen.pictures = seen.pictures + 1
    end,
    rectangle = function(how, x, y, w, h)
      if w < 0 or h < 0 or x ~= x or y ~= y then error("an area that is none") end
      seen.areas = seen.areas + 1
      for _, one in ipairs(how == "fill" and seen.texts or {}) do
        if x < one.x + #one.text * 5 and one.x < x + w and y < one.y + 8 and one.y < y + h then one.covered = true end
      end
    end,
    setScissor = function(x, y, w, h) if x and (w < 0 or h < 0) then error("a window that is none") end end,
    push = function() seen.deep = seen.deep + 1 end,
    pop = function() seen.deep = seen.deep - 1 end,
    setColor = function(r, green, b) if not (r and green and b) then error("a colour that is none") end end,
    setShader = function() end, setLineStyle = function() end, setLineWidth = function() end,
    clear = function() end, translate = function() end,
    scale = function(by) if by ~= math.floor(by) or by < 1 then error("not a whole number: " .. by) end end,
  })
  return graphics, seen
end

function stand_ins.audio()
  local sources = {}
  return strict("love.audio", {
    newSource = function(data, kind)
      local source = { data = data, kind = kind, playing = false, looping = false, loud = 1, times = 0 }
      sources[#sources + 1] = source
      function source.play(s) s.playing, s.times = true, s.times + 1 end
      function source.stop(s) s.playing = false end
      function source.pause(s) s.playing = false end
      function source.isPlaying(s) return s.playing end
      function source.setLooping(s, on) s.looping = on end
      function source.setVolume(s, volume) s.loud = volume end
      function source.setPitch(_, pitch) if not (pitch > 0) then error("a pitch that is none") end end
      function source.tell() return 0.1 end
      return source
    end,
  }), sources
end

-- A disk in memory that can be made to fail: "full", "half" (it stops halfway and says nothing), "arrives" (it
-- reports an error for what it has written). `refuses`: no room for new files with this in their name. `blind`: true, or a
-- table of names, for what can't be read just now. One that is written anew can be read again.
function stand_ins.disk()
  local disk = { files = {}, writes = 0, fails = nil, refuses = nil }
  function disk.read(name)
    if disk.blind == true or disk.blind and disk.blind[name] then return nil, "no answer" end
    return disk.files[name]
  end
  function disk.kept() return true end
  function disk.write(name, text)
    if disk.fails == "full" then return nil, "no space left" end
    if disk.refuses and name:find(disk.refuses, 1, true) then
      disk.files[name] = ""
      return nil, "no space left"
    end
    disk.writes = disk.writes + 1
    if type(disk.blind) == "table" then disk.blind[name] = nil end
    disk.files[name] = disk.fails == "half" and text:sub(1, math.floor(#text / 2)) or text
    if disk.fails == "arrives" then return nil, "error while closing" end
    return true
  end
  -- As on the web page: what is written is safe only after `store`, and a killed page starts again from there.
  function disk.like_the_web()
    local safe, writes = {}, disk.writes
    function disk.store()
      safe, writes = {}, disk.writes
      for name, text in pairs(disk.files) do safe[name] = text end
    end
    function disk.kill()
      disk.files, writes = {}, disk.writes
      for name, text in pairs(safe) do disk.files[name] = text end
    end
    function disk.kept() return writes == disk.writes end
    disk.store()
    return disk
  end
  return disk
end

-- A cloud that keeps the last save and gives it a number, and nothing more. Whatever service it will be can do that.
function stand_ins.cloud()
  local cloud = { text = nil, number = 0 }
  -- Gives true when it has stored the text: only if `base` is the number of the save it has.
  function cloud.put(text, base)
    if base ~= cloud.number then return false end
    cloud.text, cloud.number = text, cloud.number + 1
    return true
  end
  return cloud
end

return stand_ins
