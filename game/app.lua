-- The running game: what is open, and how the rules, the save, the sound and the screens work together.
--
-- What it needs from the outside stands in platform.lua, and nothing else is there for it. A test hands in its own and
-- runs all of this without a window. What the platform tells the game stands further down.
--
-- "[spots] home feed=72,1100 play=192,1100 ..." says where a finger finds what is on the screen, in real pixels.
-- With it a test can touch the finished program from outside, whatever the screen's size.

local MOMENT_PITCH = { baby = 1.35, adult = 1, elder = 0.85 }
local LOUDEST = 5

return function(platform)
  local world = platform.load("game.platform")(platform)
  local core = world.load("core")
  local app = { world = world, core = core, art = world.load("game.pack")(world.load) }
  local look = world.load("game.look")(world.draw, app.art, world.load("game.letters")(app.art.index.letters))
  app.settings = world.load("game.settings")(world.disk)
  function app.speak(language)
    app.words = world.load("game.words")(world.load, language)
    world.say("[language] %s", language) -- the web page has a few words of its own to say
  end
  app.speak(app.settings.language)
  app.home = world.load("content.home")
  app.moments = world.load("content.moments")
  app.names = world.load("content.names")
  local layout = world.load("game.layout")
  local spots_said = false
  local saving = world.load("game.saving")(core, world.disk, world.random)
  app.saving = saving -- for whoever talks to the cloud, one day

  -- Their names, in the order in which they are offered.
  local list = world.load("content.list")
  app.species, app.languages = list.species, list.languages

  app.actor = world.load("game.actor")(app.moments, app.home, world.random)
  app.touch = world.load("game.touch")(function() return app.screen.spots() end)

  -- ---- Screens. A card lies on the screen below it, which goes on living. ----

  function app.open(name, ...)
    app.touch.cancel()
    app.touch.focus = nil
    app.screen = world.load("game.screens." .. name)(app, ...)
    app.screen.name = name
    app.fresh, spots_said = true, false
    return app.screen
  end

  function app.card(name, ...)
    local below = app.screen
    app.open(name, ...).below = below
  end

  function app.close_card()
    app.touch.cancel()
    app.screen = app.screen.below
    app.fresh, spots_said = true, false
  end

  -- A line of news on the screen, for some seconds.
  function app.tell(text) app.news = { text = text, left = 5 } end

  -- ---- Sound ----

  function app.volumes()
    world.sound.volume("effects", app.settings.effects / LOUDEST)
    world.sound.volume("music", app.settings.music / LOUDEST)
  end

  function app.set(name, value)
    app.settings.set(name, value)
    if name == "music" and value > 0 then app.settings.set("radio", value) end
    if name == "language" then app.speak(value) end
    app.volumes()
    app.fresh = true
  end

  -- The radio in the room. Music plays only once somebody has asked for it.
  function app.radio()
    app.set("music", app.settings.music > 0 and 0 or app.settings.radio)
  end

  -- Shows a moment and plays its sound.
  function app.perform(name, unasked)
    local moment = app.actor.play(name, unasked)
    local sound = moment and moment.sound
    if sound == "voice" then sound = app.voice end
    if sound then world.sound.play(sound, MOMENT_PITCH[app.looks.age] or 1) end
  end

  -- What the pet on the screen looks like; during an adoption it isn't in the home yet.
  function app.show(species, coat, age)
    app.looks = { species = species, coat = coat, age = age }
    local about = world.load("content.species." .. species) -- nil for one that only a newer game knows
    app.voice = about and "voice-" .. species
    app.actor.wear(app.art.species(species, age), about and about.gait)
    app.fresh = true
  end

  -- ---- The home ----

  local function first_pet()
    local id
    for each in pairs(app.household.pets) do
      if not id or each < id then id = each end
    end
    return id and app.household.pets[id]
  end

  local function look_again()
    app.pet = first_pet()
    if app.pet then
      core.pet.step(app.pet, world.now(), world.random)
      app.show(app.pet.species, app.pet.coat, core.pet.age(app.pet))
    end
  end

  function app.open_home()
    local home, state, details = saving.open(world.now())
    world.say("[home] %s %s", state, details or "")
    if not home then return app.open("notice", app.words("save_" .. state)) end -- newer, unknown or unread
    app.household = home
    look_again()
    app.open(app.pet and "home" or "adopt")
    if state == "older" or state == "lost" then app.tell(app.words("save_" .. state)) end
  end

  -- After every deed of the player: onto the disk at once.
  local function keep()
    local fine, why = saving.write(app.household, world.now())
    if fine then
      world.say("[save] %.0f", core.household.changes(app.household))
    elseif why == "moved" or why == "newer" or why == "unknown" or why == "unread" then
      app.open_home() -- another window went on with this home; its save is the one that counts
    else
      world.say("[save failed] %s", why)
      app.tell(app.words("save_failed"))
    end
  end

  -- When the window comes to the front, another one may have gone on in the meantime.
  function app.back_in_front()
    if app.household and saving.moved() then app.open_home() end
  end

  local function deed(name, coins, moment)
    if not coins then return nil end
    world.say("[deed] %s %d", name, coins)
    if coins > 0 then
      world.sound.play("coin", 1)
      if app.screen.float then app.screen.float("+" .. coins) end
    end
    if moment then app.perform(moment) end
    keep()
    return coins
  end

  function app.adopt(species, coat, name)
    local kinds, all = {}, core.numbers.personalities
    for each in pairs(all) do kinds[#kinds + 1] = each end
    table.sort(kinds)
    local personality = kinds[core.plain.between(world.random, 1, #kinds)]
    app.pet = core.household.adopt(app.household,
      { species = species, coat = coat, personality = personality, name = name }, world.now(), world.random)
    app.show(species, coat, core.pet.age(app.pet))
    app.open("home")
    app.tell(app.words("adopted", { name = name }))
    deed("adopt", 0, "hello")
  end

  function app.care(what)
    if deed(what, core.household.care(app.household, app.pet, what), what) then return true end
    app.perform("declined")
    app.tell(app.words("declined", { name = app.pet.name }))
    return false
  end

  function app.clean_up()
    if deed("clean", core.household.clean_up(app.household, app.pet)) then world.sound.play("clean", 1) end
  end

  function app.turn_young()
    if not core.household.turn_young(app.household, app.pet) then return end
    app.was = app.looks
    app.perform("young") -- meanwhile the screen shows the old one and the new one in turn
    app.show(app.pet.species, app.pet.coat, core.pet.age(app.pet))
    app.tell(app.words("young_done", { name = app.pet.name }))
    deed("young", 0)
  end

  function app.rename(name)
    if core.household.rename(app.household, app.pet, name, world.now()) then deed("name", 0) end
  end

  -- ---- What the platform tells the game ----
  --
  -- resize(width, height, safe, shape)   the screen's size in real pixels, and the part without notches; first of all.
  --                                      A small screen says too how large it is and how round: `shape` in layout.lua
  -- update(dt), then draw()              some seconds have passed; and a new picture, at least ten times a second
  -- lively()                             asks whether something moves just now, so that more pictures would look better
  -- press(x, y), move(x, y), release(x, y)   one finger or the mouse, in real pixels
  -- key(name), text(letters)             a keyboard, if there is one: "return", "escape", "left"; true when it did something
  -- back_in_front()                      the player comes back from another window
  -- fresh = true                         something new has come, so draw soon

  function app.resize(width, height, safe, shape)
    app.view = layout(app.art.room(app.home.room), width, height, safe, shape)
    if app.screen.name == "care" and not app.view.small then app.close_card() end -- there the buttons are on the home
    app.fresh, spots_said = true, false
  end

  local function say_spots()
    local view, list = app.view, {}
    for i, spot in ipairs(app.screen.spots()) do
      local x, y = view.left + (spot.x + spot.w / 2) * view.scale, view.top + (spot.y + spot.h / 2) * view.scale
      list[i] = string.format("%s=%d,%d", (string.gsub(spot.id, " ", "_")), math.floor(x), math.floor(y))
    end
    world.say("[spots] %s %s", app.screen.name, table.concat(list, " "))
    spots_said = true
  end

  function app.update(dt)
    app.actor.update(dt)
    if app.pet then
      local poops = app.pet.poops
      local moment = core.pet.step(app.pet, world.now(), world.random)
      if moment then app.perform(moment, true) end
      if app.pet.poops > poops then world.sound.play("poop", 1) end
      local age = core.pet.age(app.pet)
      if age ~= app.looks.age then app.show(app.pet.species, app.pet.coat, age) end
    end
    -- On the web page the drawings of a species may still be on their way.
    if app.looks and not app.actor.drawing then
      app.actor.wear(app.art.species(app.looks.species, app.looks.age), app.actor.gait)
    end
    if app.news and not app.screen.below then -- it lies under a card, and waits for it to close
      app.news.left = app.news.left - dt
      if app.news.left <= 0 then app.news, app.fresh = nil, true end
    end
    local screen = app.screen
    while screen do
      if screen.update then screen.update(dt) end
      screen = screen.below
    end
    if not spots_said then say_spots() end
  end

  local function art_pixels(x, y)
    return (x - app.view.left) / app.view.scale, (y - app.view.top) / app.view.scale
  end
  function app.press(x, y)
    app.fresh = true
    if app.touch.press(art_pixels(x, y)) then world.sound.play("tap", 1) end
  end
  function app.move(x, y) app.touch.move(art_pixels(x, y)) end
  function app.release(x, y)
    app.fresh = true
    app.touch.release(art_pixels(x, y))
  end

  -- Gives true when the key did something.
  function app.key(key)
    app.fresh = true
    if app.screen.key and app.screen.key(key) then return true end
    if key ~= "escape" then return app.touch.key(key) end
    if not app.screen.below then return false end
    app.close_card()
    return true
  end

  function app.text(text)
    app.fresh = true
    if app.screen.text then app.screen.text(text) end
  end

  -- Whether something moves smoothly right now. Else ten pictures a second are plenty.
  function app.lively()
    local act = app.actor.act
    return app.fresh or app.touch.down ~= nil or (act ~= nil and (act.path or act.to) ~= nil)
      or app.screen.lively ~= nil and app.screen.lively()
  end

  function app.draw()
    app.fresh = false
    look.begin(app.view, app.touch.down, app.touch.focus)
    local function draw(screen)
      if screen.below and not app.view.small then draw(screen.below) end -- a small screen's card covers it
      screen.draw(look)
      if app.news and not screen.below then look.news(app.news.text) end
    end
    draw(app.screen)
    look.finish()
  end

  app.volumes()
  app.open_home()
  return app
end
