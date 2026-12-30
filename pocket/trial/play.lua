-- The trial for issue 68: plays today's game/ with stand-ins for a platform, on any Lua.
--
-- `on` is what the program around it provides (pc.lua on a PC, main.c on the emulated board):
--   load(path)      the function made of one Lua file, or nil when there is no such file
--   list(folder)    the names of its files
--   platform        the functions that paint.lua asks for
--   memory(what)    says how much memory Lua holds now
--   slot(name, f)   runs f and counts its work under that name; report(what) says the counts and forgets them
--   picture(name)   keeps the picture that was painted last

local on = ...
local play = {}

local DAY, HOUR = 86400, 3600
local CLOCK = 364 * DAY + 12345 -- 31 December 2026, and an odd number: 7 digits are not enough for it
local BOARDS = {
  -- The 1.8 has 368x448. Today's layout needs 232 of our pixels in height, so the trial's screen is 16 higher.
  { name = "1.8", w = 368, h = 464 },
  { name = "1.75", w = 466, h = 466 },
}
play.boards = BOARDS

-- ---- Stand-ins ----

-- The same row of numbers in every Lua, as in tests/core/run.lua.
local function chance(seed)
  local x, y, z = 1 + seed % 30268, 1 + seed % 30306, 1 + seed % 30322
  local function random()
    x, y, z = 171 * x % 30269, 172 * y % 30307, 170 * z % 30323
    return ((x + y) % 256 * 65536 + (y + z) % 256 * 256 + (z + x) % 256) / 16777216
  end
  for _ = 1, 10 do random() end
  return random
end

local function new_disk()
  local disk = { files = {} }
  function disk.read(name) return disk.files[name] end
  function disk.write(name, text)
    disk.files[name] = text
    return true
  end
  return disk
end

-- A text as one number, small enough for 32 bits.
local function add_up(sum, text)
  for i = 1, #text do sum = (sum * 31 + string.byte(text, i)) % 65521 end
  return sum
end

local function in_words(value)
  if type(value) ~= "number" then return tostring(value) end
  if value == math.floor(value) then return string.format("%d", math.floor(value)) end
  return string.format("~%.2f", value)
end

-- Writes down what the platform is asked for, and passes it on.
local function recorder(platform, story)
  local recorded = {}
  for name, does in pairs(platform) do
    recorded[name] = function(...)
      if name == "width" then return does(...) end
      local words = { name }
      for i = 1, select("#", ...) do
        local value = select(i, ...)
        if type(value) == "number" and value ~= math.floor(value) then story.broken = story.broken + 1 end
        if type(value) == "userdata" or type(value) == "table" then
          value = "it"
        elseif name == "picture" and i == 1 then
          value = add_up(0, value)
        end
        words[#words + 1] = in_words(value)
      end
      local line = table.concat(words, " ")
      story.calls = story.calls + 1
      story.sum = add_up(story.sum, line)
      if on.verbose then print("call: " .. line) end
      return does(...)
    end
  end
  return recorded
end

-- ---- The game, put together as game/main.lua does it ----

local function loader()
  local loaded = {}
  local function load(module)
    if loaded[module] == nil then
      local path = module == "core" and "core/init.lua" or string.gsub(module, "%.", "/") .. ".lua"
      local run = on.load(path)
      if not run then return nil end
      loaded[module] = run()
    end
    return loaded[module]
  end
  require = load -- core/init.lua asks for its parts this way
  return load
end

-- `o`: { board, disk, clock, seed, story, memory }
function play.start(o)
  local game = { clock = o.clock or CLOCK, disk = o.disk or new_disk() }
  local story, load = o.story, loader()
  local function memory(what) if o.memory then on.memory(what) end end

  memory("the trial itself")
  load("core")
  memory("and core/")
  local function read_table(path)
    local run = on.load(path)
    return run and run()
  end
  local art = load("game.pack")(read_table, function(part) error("a drawing is missing: " .. part) end)
  for _, folder in ipairs({ "species", "things", "rooms" }) do
    for _, name in ipairs(art.index[folder]) do art.drawing(folder, name) end
    memory("and what the drawings say about themselves: " .. #art.index[folder] .. " " .. folder)
  end
  local sounds = load("content.sounds")
  load("content.music")
  for _, name in ipairs({ "home", "moments", "names", "signs", "words.en" }) do load("content." .. name) end
  memory("and content/")

  local function say(format, ...)
    local line = string.format(format, ...)
    game.last_said = line
    if string.sub(line, 1, 6) == "[home]" then game.opened = line end
    if story then
      story.said = add_up(story.said, line)
      if on.verbose then print("said: " .. line) end
    end
  end
  local sound = { played = 0 }
  function sound.play(name, voice)
    if not (name == "voice" and voice or sounds[name]) then error("there is no sound " .. tostring(name)) end
    if story then story.said = add_up(story.said, name) end
    sound.played = sound.played + 1
  end
  function sound.volume() end

  local platform = story and recorder(on.platform, story) or on.platform
  game.paint = load("pocket.trial.paint")(art, load("content.signs"), platform)
  game.app = load("game.app")({
    load = load, list = on.list, disk = game.disk, now = function() return game.clock end,
    random = chance(o.seed or 7), sound = sound, art = art, say = say,
  })
  for _, name in ipairs({ "adopt", "home", "name", "notice", "settings" }) do load("game.screens." .. name) end
  game.app.resize(o.board.w, o.board.h)
  game.core = load("core")
  game.app.draw(game.paint)
  memory("and game/, with its first picture")

  -- So many pictures. `dt` is the time between two; the clock on the wall goes on by whole `seconds`.
  function game.live(pictures, dt, seconds, every)
    for i = 1, pictures do
      game.clock = game.clock + (seconds or 0)
      game.app.update(dt or 0.125)
      if i % (every or 1) == 0 then
        game.app.draw(game.paint)
        if story then story.pictures = story.pictures + 1 end
      end
    end
  end
  function game.spot(id)
    for _, spot in ipairs(game.app.screen.spots()) do
      if spot.id == id then return spot end
    end
  end
  function game.place(id)
    local spot = game.spot(id) or error("nothing to tap called " .. id .. " on the screen " .. game.app.screen.name)
    local view = game.app.view
    return view.left + (spot.x + spot.w / 2) * view.scale, view.top + (spot.y + spot.h / 2) * view.scale
  end
  function game.tap(id)
    local x, y = game.place(id)
    game.app.press(x, y)
    game.live(1)
    game.app.release(x, y)
    game.live(1)
  end
  return game
end

local function adopt(game, name)
  game.tap("name")
  for _ = 1, 12 do game.tap("delete") end
  for letter in string.gmatch(name, ".") do game.tap("key " .. letter) end
  game.tap("done")
  game.tap("adopt")
end

-- ---- One day and forty more, which every Lua has to tell alike ----

function play.story(board)
  local story, game, disk = nil, nil, new_disk()
  local function fresh() story.pictures, story.calls, story.sum, story.said, story.broken = 0, 0, 0, 0, 0 end
  story = {}
  fresh()
  local function tell(what)
    local pet, how = game.app.pet, ""
    if pet then
      local levels = {}
      for i, need in ipairs(game.core.pet.needs) do levels[i] = string.format("%.0f", game.core.pet.level(pet, need) * 100) end
      how = string.format("%s, %s, full to %s, %s droppings, %s coins, ", game.core.pet.age(pet), game.core.pet.mood(pet),
        table.concat(levels, " "), in_words(pet.poops), in_words(game.core.household.coins(game.app.household)))
    end
    print(string.format("story: %s, %s: %s%d pictures, %d calls (%d of them between two pixels) %d, said %d, saved %d", board.name, what, how,
      story.pictures, story.calls, story.broken, story.sum, story.said, add_up(0, disk.files["home-a.txt"] or "")))
    fresh()
  end

  game = play.start({ board = board, disk = disk, story = story })
  local app = game.app
  game.live(8)
  game.tap("other")
  game.tap("coat")
  adopt(game, "mops")
  tell("adopted")

  for _, what in ipairs({ "feed", "play", "nap", "wash", "pet" }) do
    game.tap(what)
    game.live(40, 0.0625)
  end
  tell("cared for")
  local x, y = game.place("pet")
  app.press(x, y)
  for i = 1, 40 do
    app.move(x + i % 4 * 6, y)
    game.live(1, 0.0625)
  end
  app.release(x, y)
  tell("stroked")

  game.tap("settings")
  for _, id in ipairs({ "effects less", "effects more", "music more", "rename", "delete", "key o", "done" }) do game.tap(id) end
  for i, thing in ipairs(app.art.room("mint").things) do
    if thing.name == "radio" then game.tap("radio " .. i) end
  end
  tell("settings and a new name")

  game.live(4320, 0.125, 20, 4)
  tell("a day alone")
  while app.pet.poops > 0 do game.tap("poop " .. app.pet.poops) end
  for _, what in ipairs({ "feed", "play", "nap", "wash", "feed", "feed", "feed" }) do game.tap(what) end
  tell("cleaned up and cared for again")

  local function again(what)
    game = play.start({ board = board, disk = disk, clock = game.clock + 61, story = story })
    app = game.app
    print("story: " .. board.name .. ", opened again: " .. tostring(game.opened))
    game.live(8)
    tell(what)
  end
  again("closed and opened")

  for _ = 1, 45 do
    if game.spot("young") then break end
    game.live(8, 0.125, math.floor(DAY / 8)) -- a broken number would round to even seconds with 32 bits
    game.tap("pet")
  end
  tell("grown old")
  game.tap("young")
  game.live(40, 0.0625)
  tell("young again")
  again("closed and opened once more")
end

-- ---- What 32 bits do to a clock that adds up for ever ----

function play.clocks()
  local game = play.start({ board = BOARDS[1] })
  adopt(game, "mops")
  game.live(1)
  local actor = game.app.actor
  for _, dt in ipairs({ 0.005, 1 / 60, 0.05, 0.1 }) do
    local words = {}
    for _, days in ipairs({ 0, 0.5, 1, 1.5, 2, 3, 5, 7, 10, 14, 21, 28 }) do
      actor.clock = days * DAY + 1
      actor.update(dt)
      local ticks, tick = 0, actor.pose().tick -- ten in a second
      for _ = 1, math.floor(40 / dt + 0.5) do
        actor.update(dt)
        local now = actor.pose().tick
        if now > tick then ticks = ticks + now - tick end -- less: it began anew
        tick = now
      end
      words[#words + 1] = string.format("%s d %.0f%%", tostring(days), ticks / 400 * 100)
    end
    print(string.format("CLOCK a step of %.4f s, speed after so many days: %s", dt, table.concat(words, ", ")))
  end
end

-- ---- How much work one picture is ----

local function scenes(board, each)
  local game = play.start({ board = board })
  adopt(game, "mops")
  local app = game.app
  app.news = nil
  local function scene(name, pictures, dt, before)
    if before then before() end
    each(game, name, pictures, dt)
  end
  game.live(40, 0.1) -- the greeting is over
  scene("home, the pet sits", 100, 0.1)
  scene("home, a walk", 24, 0.05, function() app.perform("wander") end)
  scene("home, being fed", 40, 0.05, function() app.care("feed") end)
  scene("home, three droppings and a line of news", 40, 0.1, function()
    for _ = 1, 40 do game.live(1, 0.1, HOUR) end
    game.live(40, 0.1)
    app.tell(app.words("declined", { name = "Mops" }))
    app.actor.act = nil
  end)
  scene("settings over the home", 40, 0.1, function() game.tap("settings") end)
  scene("typing a name over the home", 40, 0.1, function() game.tap("rename") end)
end

function play.work(board, what)
  scenes(board, function(game, name, pictures, dt)
    local app, paint = game.app, game.paint
    local function update() app.update(dt) end
    local function draw() app.draw(paint) end
    for _ = 1, pictures do
      on.slot("update", update)
      on.slot("draw", draw)
    end
    on.report(what .. ", " .. name)
  end)
end

function play.pictures(board)
  scenes(board, function(game, name, pictures, dt)
    game.live(math.floor(pictures / 4), dt)
    on.picture(board.name .. "-" .. (string.gsub(name, "[^a-z]+", "-")))
    game.live(pictures - math.floor(pictures / 4), dt)
  end)
end

-- ---- How much memory ----

function play.memory()
  local game = play.start({ board = BOARDS[1], memory = true })
  adopt(game, "mops")
  for _, id in ipairs({ "feed", "play", "nap", "wash", "pet", "settings", "rename", "done" }) do
    game.tap(id)
    game.live(20, 0.1)
  end
  on.memory("after every screen was open")
  game.live(4320, 0.1, 20, 10)
  on.memory("after a day")
end

return play
