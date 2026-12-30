-- Runs the game's tests on the real files of the game, without a window or a sound.
-- Started by tools/test-game.js, which puts this file in the place of love2d/main.lua.

local stand_ins = require("tests.stand_ins")

-- A game with a clock that the test moves. `on` may bring its own disk, art, words.
local function start(on)
  on = on or {}
  local game = { said = {}, clock = on.clock or 40000000, disk = on.disk }
  game.disk = on.disk or {
    read = function(name) return love.filesystem.getInfo(name, "file") and love.filesystem.read(name) or nil end,
    write = love.filesystem.write,
  }
  local seen, sources
  love.graphics, seen = stand_ins.graphics()
  love.audio, sources = stand_ins.audio()
  game.seen, game.sources = seen, sources

  local function say(format, ...) game.said[#game.said + 1] = string.format(format, ...) end
  local function load(module)
    if on.load and on.load[module] then return on.load[module] end
    local path = string.gsub(module, "%.", "/")
    if not love.filesystem.getInfo(path .. ".lua") and not love.filesystem.getInfo(path .. "/init.lua") then return nil end
    return require(module)
  end
  local function read_table(path)
    if on.missing and on.missing[path] then return nil end
    if on.tables and on.tables[path] then return on.tables[path] end
    if love.filesystem.getInfo(path) then return love.filesystem.load(path)() end
  end
  game.wants = {}
  local art = load("game.pack")(read_table, function(part) game.wants[part] = true end)
  local sound = load("love2d.sound")(load("love2d.synth"), load("content.sounds"), load("content.music"), love.timer.getTime, say)
  game.paint = load("love2d.paint")(art, load("content.signs"))
  game.app = load("game.app")({
    load = load,
    list = function(folder)
      local names = love.filesystem.getDirectoryItems(folder)
      for _, name in ipairs(on.more and on.more[folder] or {}) do names[#names + 1] = name end
      return names
    end,
    disk = game.disk, now = function() return game.clock end, random = love.math.random,
    sound = sound, art = art, say = say,
  })
  game.app.resize(960, 640)

  -- Lets time pass: `seconds` of the clock, in `steps` pictures.
  function game.pass(seconds, steps)
    for _ = 1, steps or 1 do
      game.clock = game.clock + seconds / (steps or 1)
      game.app.update(0.05)
      sound.update()
    end
  end
  function game.draw()
    seen.texts, seen.pictures = {}, 0
    game.app.draw(game.paint)
    if seen.deep ~= 0 then error("a push without a pop") end
    return seen
  end
  function game.spot(id)
    for _, spot in ipairs(game.app.screen.spots()) do
      if spot.id == id then return spot end
    end
  end
  -- Touches a spot the way a finger does, in real pixels.
  function game.tap(id)
    local spot = game.spot(id) or error("there is nothing to tap called " .. id .. " on the screen " .. game.app.screen.name, 2)
    local view = game.app.view
    local x, y = view.left + (spot.x + spot.w / 2) * view.scale, view.top + (spot.y + spot.h / 2) * view.scale
    game.app.press(x, y)
    game.pass(0)
    game.app.release(x, y)
    game.pass(0)
    game.draw()
  end
  function game.has_said(start_of_line)
    for _, line in ipairs(game.said) do
      if line:sub(1, #start_of_line) == start_of_line then return line end
    end
  end
  return game
end

function love.load()
  io.stdout:setvbuf("no")
  love.math.setRandomSeed(20261230)
  local tests, notes = {}, {}
  require("tests.tests")({
    test = function(name, body) tests[#tests + 1] = { name = name, body = body } end,
    note = function(...) notes[#notes + 1] = string.format(...) end,
    start = start,
    stand_ins = stand_ins,
  })
  local failed = 0
  for _, one in ipairs(tests) do
    for _, name in ipairs(love.filesystem.getDirectoryItems("")) do -- each test begins on an empty disk
      if love.filesystem.getRealDirectory(name) == love.filesystem.getSaveDirectory() then love.filesystem.remove(name) end
    end
    local fine, why = xpcall(one.body, function(what)
      local lines = { tostring(what) }
      for line in debug.traceback("", 2):gmatch("[^\n]+") do
        if line:find("tests/tests.lua", 1, true) or line:find("game/", 1, true) or line:find("love2d/", 1, true) then lines[#lines + 1] = line end
      end
      return table.concat(lines, "\n       ", 1, math.min(#lines, 6))
    end)
    if not fine then
      failed = failed + 1
      print("  RED: " .. one.name .. "\n       " .. tostring(why))
    end
  end
  print(string.format("%d passed, %d failed", #tests - failed, failed))
  for _, text in ipairs(notes) do print("  " .. text) end
  os.exit(failed == 0 and 0 or 1)
end
