-- One day in the game, from the first start to a save of a newer version, on every kind of screen. The clock, the
-- chance and the fingers are always the same, so every platform has to show, sound and save the same.
--
-- Who plays it hands in:
--   load(name)            a file of the game, or nil
--   chance(seed)          a random() that is the same everywhere
--   draw(load)            makes what draws: `draw` in game/platform.lua
--   picture(app, screen)  called for every single picture; the screen is { w, h, shape }
--   tell(text)            what else happened: a sound, a line of the log, a file written
--   scene(screen, name, app, w, h)   the end of a scene, a good moment for a photo of w x h
--
-- tests/game/run.lua plays it on every Lua with note.lua, which only writes down what is drawn, and tests/game/pictures/
-- in LÖVE.
-- When the game can do something new, it belongs in here.

local SCREENS = {
  { name = "phone", w = 1170, h = 2532, safe = { x = 0, y = 141, w = 1170, h = 2289 } },
  { name = "window", w = 960, h = 640 },
  { name = "small", w = 480, h = 320 },
  { name = "desktop", w = 1920, h = 1080 },
  -- Two pocket boards (knowledge/technical/pocket-boards.md). Nobody can type there.
  { name = "board", w = 368, h = 448, shape = { finger = 115, corner = 64 } },
  { name = "round", w = 466, h = 466, shape = { finger = 94, corner = 233 } },
}

-- A picture takes 97/1024 s. Such steps add up without an error in every Lua, and never end just where a movement
-- goes on to its next step; there 32 bits and 64 would disagree.
local STEP, SECOND = 97, 1024
local HOUR, DAY = 3600, 86400
local START = 40000000 -- the clock when the day begins: too large for a broken number with 32 bits

-- The last line of a save, see core/save.lua.
local function with_sum(text)
  local a, b = 1, 0
  for i = 1, #text do
    a = (a + string.byte(text, i)) % 65521
    b = (b + a) % 65521
  end
  return string.format("%ssum %d %d\n", text, a, b)
end

local function play(with, number, screen)
  local files, random = {}, with.chance(number)
  local full = false -- the disk
  local here = {} -- the drawings of species that have arrived
  local clock, part = START, 0
  local game, app
  local w, h = screen.w, screen.h

  -- The game starts, on the disk as it is.
  local function open()
    local new = { coming = {} }
    -- A species comes a moment after somebody has asked for it, as on the web page.
    local function soon(name)
      if string.find(name, "^art%.species%.") and not here[name] then
        new.coming[name] = new.coming[name] or 5 -- pictures from now
        return true
      end
    end
    local function load(name)
      if soon(name) then return nil end
      return with.load(name)
    end
    local sounds = load("content.sounds")
    new.app = load("game.app")({
      load = load, soon = soon, random = random, now = function() return clock end, can = { type = not screen.shape },
      draw = with.draw(load),
      say = function(format, ...) with.tell("says " .. string.format(format, ...)) end,
      disk = {
        read = function(name) return files[name] end,
        write = function(name, text)
          if full then return nil, "no room" end
          files[name] = text
          with.tell("writes " .. name .. "\n" .. text)
          return true
        end,
        kept = function() return true end,
      },
      sound = {
        play = function(name, pitch)
          local species = string.match(name, "^voice%-(.+)$")
          if not (species and load("content.species." .. species).voice or sounds[name]) then error("no sound: " .. name) end
          with.tell(string.format("plays %s at %d", name, math.floor(pitch * 100 + 0.5)))
        end,
        volume = function(kind, volume) with.tell(string.format("volume of %s %d", kind, math.floor(volume * 100 + 0.5))) end,
      },
    })
    new.app.resize(screen.w, screen.h, screen.safe, screen.shape)
    return new
  end
  local function start()
    game = open()
    app = game.app
  end

  -- `seconds` pass, with all their pictures.
  local function pass(seconds)
    for _ = 1, math.floor(seconds * SECOND / STEP) do
      part = part + STEP
      if part >= SECOND then part, clock = part - SECOND, clock + 1 end
      for what, left in pairs(game.coming) do
        game.coming[what] = left - 1
        if left == 0 then game.coming[what], here[what] = nil, true end
      end
      app.update(STEP / SECOND)
      with.picture(app, { w = w, h = h, shape = screen.shape })
    end
  end
  local function scene(name)
    pass(0.2)
    with.scene(screen.name, name, app, w, h)
  end
  -- Nobody looks for a while.
  local function skip(seconds)
    clock = clock + seconds
    pass(0.2)
  end

  local function spot(id)
    for _, one in ipairs(app.screen.spots()) do
      if one.id == id then return one end
    end
  end
  local function place(id)
    local one, view = spot(id), app.view
    if not one then error("nothing to tap called " .. id .. " on the screen " .. app.screen.name) end
    return view.left + (one.x + one.w / 2) * view.scale, view.top + (one.y + one.h / 2) * view.scale
  end
  local function tap(id)
    local x, y = place(id)
    app.press(x, y)
    pass(0.1)
    app.release(x, y)
    pass(0.1)
  end
  local function care(what)
    if spot("care") then tap("care") end -- on a small screen the four stand on a card
    tap(what)
  end
  local function text(all)
    for letter in string.gmatch(all, "[^\128-\191][\128-\191]*") do app.text(letter) end
  end

  -- ---- Somebody moves in ----

  start()
  scene("first start")
  pass(1)
  for i, species in ipairs(app.species) do
    if i > 1 then tap("other") end
    scene("looks at " .. species)
    pass(1)
    for _ = 1, #app.art.coats(species) do
      tap("coat")
      scene("another coat for " .. species .. ", " .. app.looks.coat)
    end
  end
  for _ = 1, number do tap("other") end -- another one on every screen
  tap("pet")
  scene("strokes before adopting")

  tap("name")
  if spot("delete") then
    for _ = 1, 12 do tap("delete") end
    tap("done") -- no name, so the card stays
  end
  text("zo\195\171 !")
  if spot("key q") then tap("key q") end
  text("1234")
  app.key("backspace")
  scene("types a name")
  tap("another")
  if number % 2 == 0 then -- else the one that the game suggests
    for _ = 1, 12 do app.key("backspace") end
    text("MO\195\169\195\15977")
  end
  app.key("return")
  scene("a name")
  tap("adopt")
  scene("adopted")
  pass(6)

  -- ---- Care ----

  skip(20 * HOUR)
  scene("needs a lot")
  if spot("care") then
    tap("care")
    scene("what it needs")
    tap("back")
  end
  for _, what in ipairs({ "feed", "play", "nap", "wash" }) do
    care(what)
    scene(what)
    pass(3)
  end
  for _ = 1, 4 do care("feed") end
  scene("had enough")
  pass(6)
  local x, y = place("pet")
  app.press(x, y)
  for i = 1, 24 do
    app.move(x + (i % 2) * 8 * app.view.scale, y)
    pass(0.1)
  end
  app.release(x, y)
  scene("strokes")
  for _, thing in ipairs(app.screen.spots()) do
    if string.find(thing.id, "^radio") then tap(thing.id) end
  end
  scene("radio")

  tap("settings")
  for _ = 1, 5 do tap("effects less") end
  for _ = 1, 3 do tap("effects more") end
  tap("music less")
  scene("settings")
  for _, language in ipairs(app.languages) do
    if spot("language") then
      tap("language")
      scene("in the language " .. app.settings.language .. ", one of which is " .. language)
    end
  end
  tap("rename")
  if spot("delete") then text("x") else tap("another") end
  scene("a new name")
  tap("done")
  scene("renamed")
  tap("settings")
  tap("back")

  for _, key in ipairs({ "right", "right", "left", "down", "up", "down", "return", "tab", "escape" }) do
    app.key(key)
    pass(0.1)
  end
  scene("keys")

  -- ---- Alone ----

  for i = 1, 40 do
    skip(25)
    pass(1.5)
    if i % 10 == 0 then scene("by itself " .. math.floor(i / 10)) end
  end
  for _ = 1, 30 do skip(HOUR) end
  scene("waits")
  for _ = 1, app.pet.poops do tap("poop 1") end
  scene("cleaned up")

  start()
  scene("opened again")
  w, h = screen.h, screen.w
  app.resize(w, h, nil, screen.shape)
  scene("turned")
  w, h = screen.w, screen.h
  app.resize(w, h, screen.safe, screen.shape)

  local age = app.looks.age
  for _ = 1, 60 do
    skip(DAY)
    tap("pet")
    if app.looks.age ~= age then
      age = app.looks.age
      scene(age)
    end
    if spot("young") then break end
  end
  scene("old")
  tap("young")
  scene("turns young")
  pass(4)
  scene("young again")

  -- ---- What can go wrong ----

  local first, second = game, open()
  game, app = second, second.app
  tap("pet")
  game, app = first, first.app
  app.back_in_front()
  scene("another window went on")

  full = true
  tap("pet")
  scene("no room on the disk")
  pass(6)
  full = false
  tap("pet")
  scene("room again")

  local function count(name) return tonumber(string.match(files[name], "^copy (%d+) ")) end
  local newest = count("home-a.txt") > count("home-b.txt") and "home-a.txt" or "home-b.txt"
  files[newest] = string.sub(files[newest], 1, 200)
  start()
  scene("a damaged save")
  pass(6)

  for _, name in ipairs({ "home-a.txt", "home-b.txt", "home-day.txt" }) do files[name] = string.sub(files[name], 1, 200) end
  start()
  scene("every save is damaged")

  for _, name in ipairs({ "home-a.txt", "home-b.txt" }) do files[name] = "copy 1 1 32\n" .. with_sum("fuzzbury 99\n") end
  start()
  scene("a save of a newer game")
end

-- `only` is the name of one screen, if not all are wanted.
return function(with, only)
  for number, screen in ipairs(SCREENS) do
    if not only or only == screen.name then play(with, number, screen) end
  end
end
