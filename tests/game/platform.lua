-- The small test that every platform's own part has to pass: each function of the list in game/platform.lua does what
-- stands there. LÖVE's part passes it in tests/game/tests.lua without a window, and in tests/game/pictures/ with one.
--
--   try(platform, show)
--
-- `platform` is the table that the part hands to game/app.lua, on an EMPTY disk: the test writes some files of the game.
-- `show(paint)` calls paint(), which draws one picture, and gives see(x, y): red, green and blue, from 0 to 255, of a real
-- pixel of it. The picture has to have 200x120 pixels at least. Where nothing can be seen it gives nil, and then the test only
-- finds out whether every call is accepted. An error says what is wrong.

local WIDE, HIGH = 200, 120
local LETTER = ".[\128-\191]*"

local function yes(fine, what) if not fine then error(what, 0) end end

local function files_and_time(world)
  yes(type(world.load("content.home")) == "table", 'load("content.home") gives no table')
  yes(world.load("content.nothing") == nil, "load gives something for a file that doesn't exist")
  yes(world.load("art.pack"), "the list of the drawings has to be there from the start")
  for _, species in ipairs(world.load("content.list").species) do world.soon("art.species." .. species) end
  world.soon("content.nothing")
  world.say("[platform] %s %d", "tries itself", 1)
  yes(type(world.can.type) == "boolean", "can.type is neither yes nor no")
  local now = world.now() -- game/platform.lua has seen that it is whole
  yes(world.now() >= now, "the time goes back")

  -- One that gives 1 only once in millions isn't found here. core.plain.between bears it.
  local low, high, sum = 1, 0, 0
  for _ = 1, 1000 do
    local one = world.random()
    yes(one >= 0 and one < 1, "random() gives " .. tostring(one))
    low, high, sum = math.min(low, one), math.max(high, one), sum + one
  end
  yes(low < 0.1 and high > 0.9 and sum > 400 and sum < 600, "random() isn't spread from 0 to 1")
end

local function the_disk(disk)
  for _, name in ipairs({ "home-a.txt", "hand.txt", "cloud.txt", "settings.txt" }) do
    local text, why = disk.read(name)
    yes(text == nil, "there is a " .. name .. " already. This test needs an empty disk, and must never see a player's")
    yes(why == nil, "a file that isn't there passes for one that can't be read: " .. tostring(why))
  end
  local all = {}
  for byte = 0, 255 do all[byte + 1] = string.char(byte) end
  local every = table.concat(all)
  -- hand.txt and cloud.txt too: a platform may keep them somewhere else, so that no backup takes them along.
  for i, name in ipairs({ "home-a.txt", "hand.txt", "cloud.txt", "home-broken-2.txt" }) do
    for _, text in ipairs({ every .. "\r\n" .. every .. "\n" .. i, "short\n", "", "copy " .. i .. "\n" }) do
      yes(disk.write(name, text), "it can't write " .. name)
      yes(disk.read(name) == text, name .. " has changed on the disk, " .. #text .. " bytes")
    end
  end
  for i, name in ipairs({ "home-a.txt", "hand.txt", "cloud.txt", "home-broken-2.txt" }) do
    yes(disk.read(name) == "copy " .. i .. "\n", name .. " was written over by another file")
  end
  yes(type(disk.kept()) == "boolean", "disk.kept() is neither yes nor no")
end

local function the_sound(world)
  local names = {}
  for name in pairs(world.load("content.sounds")) do names[#names + 1] = name end
  for _, species in ipairs(world.load("content.list").species) do names[#names + 1] = "voice-" .. species end
  table.sort(names)
  for _, volume in ipairs({ 0, 1, 0.2 }) do
    world.sound.volume("effects", volume)
    world.sound.volume("music", volume)
    for _, name in ipairs(names) do world.sound.play(name, volume == 1 and 1.35 or 0.85) end
    world.sound.play(names[1], 1) -- again, while it still sounds
  end
  world.sound.volume("effects", 0)
  world.sound.volume("music", 0)
end

-- ---- Drawing ----

local function near(r, g, b, colour) -- a screen may have fewer colours than the palette
  return math.abs(r - colour[1]) <= 8 and math.abs(g - colour[2]) <= 8 and math.abs(b - colour[3]) <= 8
end

local function areas(draw, art, show)
  local left, top, scale = 7, 5, 3
  local see = show(function()
    draw.begin("snow", left, top, scale)
    draw.fill("rose", 1, 2, 4, 3)
    draw.window(10, 10, 5, 6)
    draw.fill("ink", 0, 0, 40, 30)
    draw.window()
    draw.fill("leaf", 30, 20, 2, 1)
    draw.finish()
  end)
  if not see then return end
  local function is(colour, x, y, what)
    local r, g, b = see(x, y)
    yes(near(r, g, b, art.colour(colour)), string.format("%s: the pixel %d,%d is %d,%d,%d and not %s", what, x, y, r, g, b, colour))
  end
  -- The corners of an area, and the pixels just outside of them.
  local function area(colour, x, y, w, h, what)
    local x1, y1, x2, y2 = left + x * scale, top + y * scale, left + (x + w) * scale - 1, top + (y + h) * scale - 1
    for _, at in ipairs({ { x1, y1 }, { x2, y1 }, { x1, y2 }, { x2, y2 } }) do is(colour, at[1], at[2], what) end
    for _, at in ipairs({ { x1 - 1, y1 }, { x1, y1 - 1 }, { x2 + 1, y2 }, { x2, y2 + 1 } }) do is("snow", at[1], at[2], "beside " .. what) end
  end
  is("snow", 0, 0, "begin fills the whole picture")
  is("snow", WIDE - 1, HIGH - 1, "begin fills the whole picture")
  area("rose", 1, 2, 4, 3, "draw.fill")
  area("ink", 10, 10, 5, 6, "draw.window")
  area("leaf", 30, 20, 2, 1, "draw.fill once the window is gone")
end

-- One frame in the middle of the picture. Gives how many pixels it painted: all of them in the box that the pack names, and
-- only in colours of its coat. Two of those let shine through what lies beneath.
local function frame(draw, art, show, path, name, number, coat)
  local drawing, sky = art.at(path), art.colour("sky")
  local box, colours = drawing.ages[name].frames[number], drawing.coats[coat]
  local x, y = math.floor(WIDE / 2), HIGH - 10
  local see = show(function()
    draw.begin("sky", 0, 0, 1)
    draw.frame(path, name, number, coat, x, y)
    draw.finish()
  end)
  if not see then return end
  local who, painted = path .. " as " .. name .. ", frame " .. number, 0
  local x1, y1 = x - box[5], y - box[6]
  for b = 0, HIGH - 1 do
    for a = 0, WIDE - 1 do
      local red, green, blue = see(a, b)
      if not near(red, green, blue, sky) then
        painted = painted + 1
        yes(a >= x1 and a < x1 + box[3] and b >= y1 and b < y1 + box[4], who .. " paints beside its place, at " .. a .. "," .. b)
        local fine = false
        for _, one in ipairs(colours) do
          local c, mixed = art.index.colours[one], {}
          for k = 1, 3 do mixed[k] = (c[k] * c[4] + sky[k] * (255 - c[4])) / 255 end
          fine = fine or near(red, green, blue, mixed)
        end
        yes(fine, string.format("%s has a colour that its coat %s lacks: %d,%d,%d", who, colours.name, red, green, blue))
      end
    end
  end
  return painted
end

-- Sunlight on the floor has no body: all of it lies in the frame for shadow and light.
local function drawing(draw, art, show, path)
  local about = art.at(path)
  if not about then return end -- still on its way
  local names = {}
  for name in pairs(about.ages) do names[#names + 1] = name end
  table.sort(names)
  for i, name in ipairs(names) do
    local age = about.ages[name]
    for coat = 1, i == 1 and #about.coats or 1 do -- one age in every coat, the others in the usual one
      local body = frame(draw, art, show, path, name, art.frame(age, 0), coat)
      local shade = age.shadow and frame(draw, art, show, path, name, age.shadow, coat)
      if body then
        yes(not age.shadow or shade > 0, path .. " as " .. name .. " has no shadow and no light")
        yes(body > 0 or age.shadow, path .. " as " .. name .. " shows nothing")
      end
    end
  end
end

-- Each letter paints inside of its own width, and the next one stands right behind the gap.
local function letters(draw, art, show)
  local about = art.index.letters
  local all, at = {}, 0
  for letter in string.gmatch(about.letters, LETTER) do
    at = at + 1
    all[at] = { text = letter, w = about.wide[at] }
  end
  for first = 1, #all, 8 do
    local line, w = {}, 0
    for i = first, math.min(first + 7, #all) do
      line[#line + 1] = all[i].text
      all[i].x, w = w, w + all[i].w + about.gap
    end
    local x, y = 10, 20
    local see = show(function()
      draw.begin("snow", 0, 0, 1)
      draw.text("ink", table.concat(line), x, y)
      for i = first, math.min(first + 7, #all) do draw.text("ink", all[i].text, x + all[i].x, y + 40) end
      draw.finish()
    end)
    if see then
      local snow, inside = art.colour("snow"), {}
      for i = first, math.min(first + 7, #all) do
        local one, painted = all[i], 0
        for a = one.x, one.x + one.w - 1 do
          inside[a] = true
          for b = 0, about.height - 1 do
            local r, g, blue = see(x + a, y + b)
            local again = near(r, g, blue, snow)
            if not again then painted = painted + 1 end
            r, g, blue = see(x + a, y + 40 + b)
            yes(again == near(r, g, blue, snow), 'the letter "' .. one.text .. '" stands somewhere else in a line than by itself')
          end
        end
        yes((painted > 0) == (one.text ~= " "), 'the letter "' .. one.text .. '" shows ' .. painted .. " pixels")
      end
      for a = -5, w + 5 do
        for b = -5, about.height + 5 do
          local r, g, blue = see(x + a, y + b)
          yes(inside[a] and b >= 0 and b < about.height or near(r, g, blue, snow), "the line " .. table.concat(line) .. " paints beside its letters")
        end
      end
    end
  end
end

return function(platform, show)
  local world = platform.load("game.platform")(platform) -- whether anything is missing
  local art = world.load("game.pack")(world.load)
  files_and_time(world)
  the_disk(world.disk)
  the_sound(world)
  areas(world.draw, art, show)
  local index = art.index
  for _, folder in ipairs({ "species", "things", "signs" }) do
    for _, name in ipairs(index[folder]) do drawing(world.draw, art, show, folder .. "/" .. name) end
  end
  letters(world.draw, art, show)
end
