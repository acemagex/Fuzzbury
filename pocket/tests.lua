-- What the player is tried with on an emulated board, by pocket/try.js. main/tests.c hands in the board's part of the list
-- in game/platform.lua, and a few ways to look at what comes out of it:
--
--   lab.board                 "1.8" or "1.75"
--   lab.see(x, y)             red, green and blue of a pixel on the screen
--   lab.size(w, h)            the screen is turned
--   lab.picture(name)         the last picture, into the log
--   lab.quiet()               waits until nothing sounds any more
--   lab.heard(name, again)    from now on this sound comes to the speaker and nothing else; gives how long it is
--   lab.text(file)            a file as text, for the tests of core/
--   lab.memory(what)          says how much is free
--   lab.clock()               seconds since the start

return function(platform, lab)
  local SCREENS = { ["1.8"] = "board", ["1.75"] = "round" } -- as day.lua calls them

  local began = lab.clock()
  local function done(what, ...)
    print(string.format("PASSED in %d s: " .. what, lab.clock() - began, ...))
    began = lab.clock()
  end
  local function run_text(name) return assert(load(lab.text(name), "@" .. name, "t"))() end

  -- The rules, on the board's own Lua.
  if lab.board == "1.8" then
    FUZZBURY_FILES = setmetatable({}, { __index = function(_, name) return lab.text(name) end })
    assert(run_text("tests/core/run.lua") == 0, "tests of core/ failed")
    FUZZBURY_FILES = nil
    collectgarbage()
    done("the tests of core/")
  end

  -- Each function of the list does what stands there.
  local pictures = 0
  platform.load("tests.game.platform")(platform, function(paint)
    paint()
    pictures = pictures + 1
    return lab.see
  end)
  done("the small test of tests/game/platform.lua, seen in %d pictures", pictures)

  -- Every sound comes to the speaker as tools/sounds.js made it.
  local sounds, seconds = {}, 0
  for name in pairs(platform.load("content.sounds")) do sounds[#sounds + 1] = name end
  for _, species in ipairs(platform.load("content.list").species) do sounds[#sounds + 1] = "voice-" .. species end
  lab.quiet()
  platform.sound.volume("music", 1)
  seconds = seconds + lab.heard("music", true)
  platform.sound.volume("music", 0)
  platform.sound.volume("effects", 1)
  for _, name in ipairs(sounds) do
    platform.sound.play(name, 1)
    seconds = seconds + lab.heard(name, false)
  end
  platform.sound.volume("effects", 0)
  done("the tune and %d sounds, %.1f s of them, sample for sample", #sounds, seconds)

  -- The day of tests/game/day.lua, with everything really painted. Its lines have to be those of a PC.
  local cage = run_text("tests/core/cage.lua")
  local digits = platform.load("core.plain").digits
  local note, lines = platform.load("tests.game.note"), platform.load("tests.game.lines")(digits)
  platform.load("tests.game.day")({
    load = platform.load, chance = cage.chance, tell = lines.tell,
    draw = function(load_here)
      local noted, both = note(load_here, digits, lines.tell), {}
      for name, draw in pairs(platform.draw) do
        both[name] = function(...)
          noted[name](...)
          draw(...)
        end
      end
      return both
    end,
    picture = function(app, screen)
      lab.size(screen.w, screen.h)
      lines.picture()
      app.draw()
    end,
    scene = function(screen, name)
      local title = screen .. ", " .. name
      print("story: " .. lines.scene(title))
      lab.picture(title)
    end,
  }, SCREENS[lab.board])
  done("the day, %d scenes", #lines)
  lab.memory("after all of it")
end
