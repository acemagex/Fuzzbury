-- ONLY FOR ISSUE 68, never on main: runs in the place of pocket/tests.lua and looks at three things of the whole game on the
-- emulated board: the work and the memory for one picture, and the pet's breath where its clock starts anew.
--
--   lab.slot(name, f, ...)   runs f and counts its work as "update" or "draw"; lab.report(what) says it and forgets it

return function(platform, lab)
  local SCREENS = {
    ["1.8"] = { 368, 448, { finger = 115, corner = 64 } },
    ["1.75"] = { 466, 466, { finger = 94, corner = 233 } },
  }
  local STEP, SECOND = 97, 1024 -- as in tests/game/day.lua

  local chance = assert(load(lab.text("tests/core/cage.lua"), "@cage", "t"))().chance(7)
  -- Few enough digits that every sum below is exact.
  local function random() return math.floor(chance() * 256) / 256 end

  local clock, files = 40000000, {}
  local function open(draw)
    local app = platform.load("game.app")({
      load = platform.load, soon = platform.soon, random = random, now = function() return clock end, say = platform.say,
      can = platform.can, sound = platform.sound, draw = draw,
      disk = {
        read = function(name) return files[name] end,
        write = function(name, text) files[name] = text return true end,
        kept = function() return true end,
      },
    })
    app.resize(SCREENS[lab.board][1], SCREENS[lab.board][2], nil, SCREENS[lab.board][3])
    return app
  end

  local app = open(platform.draw)
  local function pass(seconds, what)
    for _ = 1, math.floor(seconds * SECOND / STEP) do
      if what then
        lab.slot("update", app.update, STEP / SECOND)
        lab.slot("draw", app.draw)
      else
        app.update(STEP / SECOND)
        app.draw()
      end
    end
    if what then
      lab.report(what)
      lab.memory(what .. ", as it is")
      collectgarbage()
      collectgarbage()
      lab.memory(what .. ", tidied up")
    end
  end
  local function tap(id)
    for _, spot in ipairs(app.screen.spots()) do
      if spot.id == id then
        local view = app.view
        local x, y = view.left + (spot.x + spot.w / 2) * view.scale, view.top + (spot.y + spot.h / 2) * view.scale
        app.press(x, y)
        app.update(0.0625)
        app.release(x, y)
        return
      end
    end
    error("no " .. id .. " on the screen " .. app.screen.name)
  end
  local function still() -- until the pet has done what it is doing
    repeat pass(0.2) until not app.actor.act
  end

  -- ---- Work and memory ----

  pass(1)
  pass(2, "adopting")
  tap("name")
  pass(0.5)
  pass(2, "names")
  tap("done")
  tap("adopt")
  pass(6)
  still()
  pass(4, "home")
  app.actor.play("wander")
  pass(0.2)
  pass(1, "walks")
  still()
  clock = clock + 20 * 3600
  pass(1)
  still()
  pass(2, "home with droppings and news")
  tap("care")
  pass(0.3)
  pass(2, "care card")
  tap("feed")
  pass(1.5, "being fed")
  still()
  tap("settings")
  pass(0.3)
  pass(2, "settings")
  tap("back")
  pass(60)
  lab.memory("after a minute more")

  -- ---- The breath ----

  -- Every number that is asked for here is exact, so whole numbers can say beside it which frame has to be shown.
  local shown
  local nothing = {}
  for name in pairs(platform.draw) do nothing[name] = function() end end
  nothing.frame = function(name, _, number) if string.find(name, "^species/") then shown = number end end
  app = open(nothing)
  app.update(STEP / SECOND)
  local actor = app.actor
  local breath = actor.drawing.breath
  local function frame_at(tick)
    tick = tick % breath.length
    for _, step in ipairs(breath) do
      tick = tick - step[1]
      if tick < 0 then return step[2] end
    end
  end
  local units = math.floor(actor.clock * SECOND) -- of 1/1024 s
  assert(units == actor.clock * SECOND, "the start is not exact")
  local pictures, others, restarts, last, longest, run = 0, 0, 0, actor.clock, 0, 0
  local near = {}
  while restarts < 3 do
    actor.act = nil -- it only sits and breathes, however long that takes
    app.update(STEP / SECOND)
    units = units + STEP
    local wanted, got = frame_at(units * 10 // SECOND), frame_at(actor.pose().tick)
    pictures = pictures + 1
    if wanted ~= got then
      others, run = others + 1, run + 1
      longest = math.max(longest, run)
    else
      run = 0
    end
    if actor.clock < last then
      restarts = restarts + 1
      print(string.format("BREATH begins anew after %.3f s, at %.5f", last, actor.clock))
      near = {}
    end
    last = actor.clock
    if restarts > 0 and #near < 40 then
      app.draw()
      near[#near + 1] = string.format("%d%s", wanted, got == wanted and "" or "/" .. got)
      if #near == 40 then print("BREATH wanted/shown: " .. table.concat(near, " ")) end
    end
  end
  print(string.format("BREATH %d pictures, %d of them with another frame, at most %d in a row; one breath is %d ticks", pictures, others, longest, breath.length))
end
