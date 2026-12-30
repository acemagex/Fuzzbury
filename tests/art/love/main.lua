-- Reads the packed art as the game does, and says what every look adds up to; tools/test-art.js compares.
--
--   lovec tests/art/love <folder of the pack>                without a window
--   lovec tests/art/love <folder of the pack> --show <png>   draws the furnished room in a window, saves it, quits

local folder, show

local function load(name) return assert(loadfile(folder .. "/" .. name))() end
local function picture(name)
  local file = assert(io.open(folder .. "/" .. name, "rb"))
  local bytes = file:read("*a")
  file:close()
  return love.image.newImageData(love.filesystem.newFileData(bytes, name))
end

local PAD, GROUND = 12, 5 -- empty pixels around a drawing, and the colour under it
local reader

local function canvas(w, h) -- of the palette's numbers, all on one ground
  local c = { w = w, h = h }
  for i = 0, w * h - 1 do c[i] = GROUND end
  return c
end

local function paint(to, numbers, frame, coat, x, y, flip)
  for b = 0, frame[4] - 1 do
    for a = 0, frame[3] - 1 do
      local n = math.floor(numbers:getPixel(frame[1] + a, frame[2] + b) * 255 + 0.5)
      local X, Y = x - frame[5] + a, y - frame[6] + b
      if flip then X = 2 * x - 1 - X end
      if n > 0 and X >= 0 and Y >= 0 and X < to.w and Y < to.h then
        local colour, at = coat[n], Y * to.w + X
        if colour == 1 then colour = reader.pack.colours[to[at]][5] elseif colour == 2 then colour = reader.pack.colours[to[at]][6] end
        to[at] = colour
      end
    end
  end
end

local function stand(to, age, numbers, frame, coat, x, y, flip)
  if age.shadow then paint(to, numbers, age.frames[age.shadow], coat, x, y, flip) end
  paint(to, numbers, age.frames[frame], coat, x, y, flip)
end

local function add(sum, c)
  for i = 0, c.w * c.h - 1 do sum = (sum * 31 + c[i]) % 2147483647 end
  return sum
end

local function test()
  for _, kind in ipairs({ "species", "things", "signs" }) do
    for _, name in ipairs(reader.pack[kind]) do
      local record = load(kind .. "/" .. name .. ".lua")
      local ages = {}
      for age_name in pairs(record.ages) do ages[#ages + 1] = age_name end
      table.sort(ages)
      for _, age_name in ipairs(ages) do
        local age = record.ages[age_name]
        local numbers = picture(age.picture)
        for _, coat in ipairs(record.coats) do
          local sum, looks = 7, 0
          local function look(frame, flip)
            local c = canvas(age.w + 2 * PAD, age.h + 2 * PAD)
            stand(c, age, numbers, frame, coat, PAD + age.w / 2, PAD + age.h, flip)
            sum, looks = add(sum, c), looks + 1
          end
          for tick = 0, age.breath.length - 1 do look(reader.frame(age, tick)) end
          for _, moment in ipairs(age.moments) do
            for since = 0, moment.length - 1 do
              look(reader.frame(age, since, moment, since))
              look(reader.frame(age, since + math.floor(age.breath.length / 2), moment, since))
            end
          end
          look(reader.frame(age, 0), true)
          local facts = ""
          for _, m in ipairs(age.moments) do facts = facts .. (", %s %d"):format(m.name, m.weight) end
          if kind == "things" then facts = facts .. ", " .. record.place end
          print(("%s/%s %s %s: %d looks %d%s"):format(kind, name, age_name, coat.name, looks, sum, facts))
        end
      end
    end
  end
  for _, name in ipairs(reader.pack.rooms) do
    local record = load("rooms/" .. name .. ".lua")
    local age = record.ages.one
    local c = canvas(age.w, age.h)
    paint(c, picture(age.picture), age.frames[1], record.coats[1], 0, 0)
    local empty = add(7, c)
    for _, t in ipairs(record.things) do
      local thing = load("things/" .. t.name .. ".lua")
      local coat
      for _, k in ipairs(thing.coats) do if k.name == t.coat then coat = k end end
      stand(c, thing.ages.one, picture(thing.ages.one.picture), reader.frame(thing.ages.one, 0), coat, t.x, t.y, t.flip)
    end
    local m = record.middle
    print(("rooms/%s: %d empty, %d furnished, floor %d, middle %d %d %d %d"):format(name, empty, add(7, c), record.floor, m.x, m.y, m.w, m.h))
  end
  print("read to the end")
end

local function draw()
  local scene = love.graphics.newCanvas(240, 320, { dpiscale = 1 })
  scene:setFilter("nearest", "nearest")
  love.graphics.setCanvas(scene)
  local function put(it, x, y, flip)
    if it.age.shadow then reader.draw(it, it.age.shadow, x, y, flip) end
    reader.draw(it, reader.frame(it.age, 0), x, y, flip)
  end
  local room = reader.open("rooms", reader.pack.rooms[1])
  reader.draw(room, 1, 0, 0)
  for _, t in ipairs(room.record.things) do put(reader.open("things", t.name, "one", t.coat), t.x, t.y, t.flip) end
  put(reader.open("species", "cat", "adult"), 66, 186)
  put(reader.open("species", "dog", "adult"), 116, 224)
  put(reader.open("species", "snail", "adult"), 176, 224)
  love.graphics.setCanvas()
  local file = assert(io.open(show, "wb"))
  file:write(scene:newImageData():encode("png"):getString())
  file:close()
  love.graphics.setFont(reader.font())
  love.graphics.setColor(1, 1, 1)
  love.graphics.draw(scene, 0, 0, 0, 2, 2)
  love.graphics.scale(2, 2)
  love.graphics.setColor(0.17, 0.13, 0.25)
  love.graphics.printf("read from the pack, 3 pets!", 0, 4, 240, "center")
end

-- Says what went wrong and ends, instead of LÖVE's blue screen, which waits for somebody to close it.
function love.errorhandler(message)
  print(debug.traceback(message, 2))
  io.flush()
  return function() return 1 end
end

function love.load(args)
  folder = args[1]
  for i, word in ipairs(args) do if word == "--show" then show = args[i + 1] end end
  reader = require("reader")(load, picture)
  if show then
    draw()
    love.graphics.captureScreenshot(function(shot)
      local file = assert(io.open((show:gsub("%.png$", "-window.png")), "wb"))
      file:write(shot:encode("png"):getString())
      file:close()
      love.event.quit()
    end)
    love.draw = function() end
    love.graphics.present()
    return
  end
  local fine, failed = xpcall(test, debug.traceback)
  if not fine then print(failed) end
  io.flush()
  os.exit(fine and 0 or 1)
end
