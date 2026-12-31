-- What the game has to do, tried on its real files. How it runs: tests/game/main.lua.

local HOUR, DAY = 3600, 86400
local SLOTS = { "home-a.txt", "home-b.txt" }

return function(t)
  local test, start = t.test, t.start
  local core = require("core")

  local function same(got, wanted, what)
    if got ~= wanted then error((what or "it") .. " is " .. tostring(got) .. " instead of " .. tostring(wanted), 2) end
  end
  local function yes(value, what) if not value then error("not so: " .. what, 2) end end

  local function adopt(on)
    local game = start(on)
    same(game.app.screen.name, "adopt", "the first screen")
    game.tap("adopt")
    same(game.app.screen.name, "home", "the screen after an adoption")
    return game
  end
  local function number(text) return tonumber(string.match(text or "", "^copy (%d+) ")) or 0 end
  -- The files of the newest copy and of the one before.
  local function newest(disk)
    if number(disk.read(SLOTS[1])) > number(disk.read(SLOTS[2])) then return SLOTS[1], SLOTS[2] end
    return SLOTS[2], SLOTS[1]
  end
  -- A copy with other content, and with sums that are right, as another version of the game would write it.
  local function first_line(count, when) return string.format("copy %d %d %d\n", count, when, (count * 31 + when) % 9973) end
  local function rewrite(text, change, count)
    local old, when, body = text:match("^copy (%d+) (%d+)[^\n]*\n(.*)sum [^\n]*\n$")
    body = change(body)
    local a, b = 1, 0
    for i = 1, #body do
      a = (a + body:byte(i)) % 65521
      b = (b + a) % 65521
    end
    return first_line(count or tonumber(old), tonumber(when)) .. body .. string.format("sum %d %d\n", a, b)
  end
  local function files_of(disk)
    local files = {}
    for name, text in pairs(disk.files) do files[name] = text end
    return files
  end
  local function on_disk(files)
    local disk = t.stand_ins.disk()
    disk.files = files_of({ files = files })
    return disk
  end
  local ALL = { SLOTS[1], SLOTS[2], "home-day.txt" }
  local function has_text(seen, text)
    for _, one in ipairs(seen.texts) do if one.text:find(text, 1, true) then return true end end
    return false
  end

  -- ---- A pet lives there ----

  test("the first start: choose, name, adopt", function()
    local game = start()
    local app = game.app
    same(app.screen.name, "adopt", "the first screen")
    game.draw()
    local first = app.looks.species
    game.tap("other")
    yes(app.looks.species ~= first, "another species after a tap on 'other'")
    local coat = app.looks.coat
    game.tap("coat")
    yes(app.looks.coat ~= coat, "another coat after a tap on 'coat'")
    game.tap("name")
    same(app.screen.name, "name", "the screen after a tap on 'name'")
    for _ = 1, 12 do game.tap("delete") end
    for _, key in ipairs({ "key m", "key o", "key p", "key s" }) do game.tap(key) end
    game.tap("done")
    yes(has_text(game.draw(), "mops"), "the new name is on the screen")
    game.tap("adopt")
    same(app.pet.name, "Mops", "the pet's name")
    same(app.pet.species, app.looks.species, "the pet's species")
    same(core.pet.age(app.pet), "baby", "its age")
    yes(core.numbers.personalities[app.pet.personality], "it has a personality")
    yes(love.filesystem.getInfo("home-a.txt"), "the save is on the disk right after the adoption")
    game.draw()
  end)

  test("every kind of care, with its coins and its sound", function()
    local game = adopt()
    local app = game.app
    game.pass(20 * HOUR)
    for _, what in ipairs({ "feed", "play", "nap", "wash" }) do
      local need = core.numbers.cares[what].need
      local before, coins = core.pet.level(app.pet, need), core.household.coins(app.household)
      game.tap(what)
      yes(core.pet.level(app.pet, need) > before, what .. " fills " .. need)
      same(core.household.coins(app.household), coins + core.numbers.cares[what].coins, "the coins after " .. what)
      same(app.actor.act.name, what, "what the pet shows after " .. what)
    end
    local fun = app.pet.fun
    game.tap("pet")
    yes(app.pet.fun > fun, "stroking makes fun")
    yes(game.has_said("[sound] munch") and game.has_said("[sound] coin") and game.has_said("[sound] voice"), "it could be heard")

    for _ = 1, 3 do game.tap("feed") end
    same(app.actor.act.name, "declined", "what a full pet shows")
    yes(app.news and has_text(game.draw(), "enough"), "and it says so")
  end)

  test("poop comes with time and goes with a tap", function()
    local game = adopt()
    game.pass(15 * HOUR)
    local poops, coins = game.app.pet.poops, core.household.coins(game.app.household)
    yes(poops > 0, "there is a poop after 15 hours")
    game.tap("poop " .. poops)
    same(game.app.pet.poops, poops - 1, "the poops after a tap")
    same(core.household.coins(game.app.household), coins + 1, "the coins after it")
  end)

  test("it grows up, grows old and turns young again", function()
    local game = adopt()
    local app, ages = game.app, {}
    for _ = 1, 40 do
      game.pass(DAY)
      game.tap("pet")
      if app.looks.age ~= ages[#ages] then ages[#ages + 1] = app.looks.age end
    end
    same(table.concat(ages, " "), "baby adult elder", "the ages it had")
    local name = app.pet.name
    game.tap("young")
    same(core.pet.age(app.pet), "baby", "its age afterwards")
    same(app.pet.lives, 2, "its lives")
    same(app.pet.name, name, "its name")
    yes(not game.spot("young"), "the button is gone")
    for _ = 1, 60 do
      game.pass(1 / 20)
      game.draw()
    end
  end)

  test("it idles by the rules for a day, and everything it does has a picture and a sound", function()
    local game = adopt()
    local seen = {}
    for _ = 1, 4000 do
      game.pass(20, 4)
      game.app.actor.update(15) -- the pet has finished by then
      local act = game.app.actor.act
      if act then seen[act.name] = true end
    end
    for _, moment in ipairs(core.numbers.idle.moments) do
      yes(game.app.moments[moment], "content/moments.lua has " .. moment)
      game.app.perform(moment)
      for _ = 1, 30 do
        game.app.actor.update(0.1)
        game.draw()
      end
    end
    local walks = game.app.home.walks
    local x, y = game.app.actor.x, game.app.actor.y
    yes(x >= walks[1] and x <= walks[3] and y >= walks[2] and y <= walks[4], "it is still on the floor")
  end)

  -- ---- Saving ----

  test("jump ahead, save, restart: everything is as it was", function()
    local game = adopt()
    for _ = 1, 5 do
      game.pass(9 * HOUR)
      for _, what in ipairs({ "feed", "play", "nap", "wash", "pet" }) do game.tap(what) end
      if game.app.pet.poops > 0 then game.tap("poop 1") end
    end
    local before = core.save.write(game.app.household)
    local again = start({ clock = game.clock })
    same(again.has_said("[home]"), "[home] fine ", "how the save was opened")
    same(again.app.screen.name, "home", "the first screen")
    same(core.save.write(again.app.household), before, "the home after a restart")
    same(again.app.household.hand, game.app.household.hand, "this device's label")

    -- A week later nothing is lost either; both go through the same time.
    local later = start({ clock = game.clock + 7 * DAY })
    same(later.app.pet.name, game.app.pet.name, "the name after a week")
    same(core.household.coins(later.app.household), core.household.coins(game.app.household), "the coins after a week")
    t.note("a save takes %d bytes on the disk", #love.filesystem.read("home-a.txt"))
  end)

  local DAMAGE = {
    ["cut off"] = function(text) return text:sub(1, #text - 40) end,
    ["one letter wrong"] = function(text) return (text:gsub("name ([A-Z])", "name X%1", 1)) end,
    ["empty"] = function() return "" end,
    ["full of zeros"] = function(text) return ("\0"):rep(#text) end,
    ["gone"] = function() return nil end,
  }
  for how, damage in pairs(DAMAGE) do
    test("the newest copy is " .. how .. ": the one before is opened", function()
      local disk = t.stand_ins.disk()
      local game = adopt({ disk = disk })
      game.pass(9 * HOUR)
      game.tap("feed")
      local before, hand = core.save.write(game.app.household), game.app.household.hand
      game.pass(HOUR)
      game.tap("play")
      local last = newest(disk)
      disk.files[last] = damage(disk.files[last])

      local again = start({ disk = disk, clock = game.clock })
      yes(again.has_said("[home] older"), "it says that it opened an older copy")
      yes(again.app.news, "the player hears of it")
      yes(again.app.household.hand ~= hand, "a new label for this device, as a merge needs")
      same(disk.files["hand.txt"], again.app.household.hand, "the label on the disk")
      local old = core.save.read(before, hand)
      for id, p in pairs(old.pets) do core.pet.step(p, game.clock, love.math.random) same(again.app.pet.id, id, "the pet") end
      same(again.app.pet.food, old.pets[again.app.pet.id].food, "how full it is")
      same(core.household.coins(again.app.household), core.household.coins(old), "the coins")

      -- And it goes on from there without another alarm.
      again.tap("wash")
      local third = start({ disk = disk, clock = game.clock })
      yes(third.has_said("[home] fine"), "the next start is a usual one: " .. table.concat(third.said, "; "))
      same(core.household.changes(third.app.household), core.household.changes(again.app.household), "the deeds")
    end)
  end

  test("both copies are damaged: the one from an earlier day is opened", function()
    local disk = t.stand_ins.disk()
    local game = adopt({ disk = disk })
    game.pass(2 * DAY)
    game = start({ disk = disk, clock = game.clock })
    yes(disk.files["home-day.txt"], "there is a copy from an earlier day")
    for _ = 1, 3 do game.tap("pet") end
    disk.files[SLOTS[1]], disk.files[SLOTS[2]] = "rubbish", nil
    local again = start({ disk = disk, clock = game.clock })
    yes(again.has_said("[home] older"), "it says so")
    same(again.app.pet.name, game.app.pet.name, "the pet")
  end)

  test("the copy from an earlier day is renewed, also after a clock that ran ahead", function()
    local disk = t.stand_ins.disk()
    local clock = 40000000
    adopt({ disk = disk, clock = clock + 900 * DAY })
    local before = disk.files["home-day.txt"] -- from a day that is far away
    start({ disk = disk, clock = clock }).tap("pet")
    yes(disk.files["home-day.txt"] ~= before, "it is renewed")
    before = disk.files["home-day.txt"]
    start({ disk = disk, clock = clock + 2 * HOUR }).tap("pet")
    start({ disk = disk, clock = clock + 3 * HOUR })
    same(disk.files["home-day.txt"], before, "the copy on the same day")
  end)

  test("no copy can be read: a new home, and the broken ones are kept", function()
    local disk = t.stand_ins.disk()
    adopt({ disk = disk })
    for _, name in ipairs({ SLOTS[1], SLOTS[2], "home-day.txt" }) do disk.files[name] = "rubbish in " .. name end
    local again = start({ disk = disk })
    yes(again.has_said("[home] lost"), "it says so")
    yes(again.app.news, "the player hears of it")
    same(again.app.screen.name, "adopt", "the screen")
    for _, name in ipairs(SLOTS) do yes(disk.files["home-broken.txt"]:find("rubbish in " .. name, 1, true), name .. " is kept") end
    again.tap("adopt")
    yes(start({ disk = disk }).has_said("[home] fine"), "the next start is a usual one")
  end)

  -- A newer game's save, and one that this version can't make sense of though nothing in it is damaged:
  -- a mistake of ours, which an update can put right.
  local FOREIGN = {
    newer = function(body) return (body:gsub("^fuzzbury %d+", "fuzzbury " .. core.save.version + 1)) end,
    unknown = function(body) return body .. "toy all ball 1\n" end,
  }
  for what, change in pairs(FOREIGN) do
    test("a save that is " .. what .. " to this version is left alone", function()
      local disk = t.stand_ins.disk()
      local game = adopt({ disk = disk })
      game.tap("pet")
      start({ disk = disk, clock = game.clock })
      for _, name in ipairs(ALL) do disk.files[name] = rewrite(disk.files[name], change) end
      local before = files_of(disk)

      local again = start({ disk = disk, clock = game.clock })
      yes(again.has_said("[home] " .. what), "it says so: " .. again.has_said("[home]"))
      same(again.app.screen.name, "notice", "the screen")
      yes(has_text(again.draw(), "update"), "the player hears what to do")
      again.pass(DAY, 10)
      again.app.press(400, 300)
      again.app.release(400, 300)
      again.app.key("return")
      again.app.back_in_front()
      for name, text in pairs(disk.files) do same(text, before[name], name) end
    end)

    test("a game that is " .. what .. " takes over while this one runs", function()
      local disk = t.stand_ins.disk()
      local saving = require("game.saving")(core, disk, love.math.random)
      local home = saving.open(40000000)
      core.household.adopt(home, { species = "dog", coat = "honey", personality = "calm", name = "Bo" }, 40000000, love.math.random)
      yes(saving.write(home, 40000000), "it saves")
      disk.files[SLOTS[2]] = rewrite(disk.files[SLOTS[1]], change, 9)
      local before = files_of(disk)
      yes(not saving.write(home, 40000000), "it doesn't save any more")
      local _, state = saving.open(40000000)
      same(state, what, "how the save was opened")
      same(saving.sendable(40000000), nil, "what may be sent then")
      for name, text in pairs(disk.files) do same(text, before[name], name) end
    end)
  end

  test("a home that the rules couldn't read again is not written", function()
    local disk = t.stand_ins.disk()
    local game = adopt({ disk = disk })
    game.tap("pet")
    local before = files_of(disk)
    game.app.pet.named_by = "nobody22"
    game.tap("feed")
    game.tap("play")
    yes(game.has_said("[save failed]") and game.app.news, "the player hears of it")
    for name, text in pairs(before) do same(disk.files[name], text, name) end
  end)

  test("a home that was lost stays in home-broken.txt, whatever breaks later", function()
    local disk = t.stand_ins.disk()
    local function break_all(name) for _, file in ipairs(ALL) do disk.files[file] = (disk.files[file] or "\npet x name Bo"):gsub("name %a+", "name " .. name, 1) end end
    adopt({ disk = disk }).tap("pet")
    break_all("First")
    local game = start({ disk = disk })
    game.tap("adopt")
    for _ = 1, 3 do game.tap("pet") end
    disk.files[newest(disk)] = ""
    game = start({ disk = disk })
    yes(game.has_said("[home] older"), "one copy was damaged")
    yes(disk.files["home-broken.txt"]:find("name First", 1, true), "the home that was lost is still there")
    break_all("Second")
    start({ disk = disk }).tap("adopt")
    local kept = ""
    for name, text in pairs(disk.files) do if name:find("broken") then kept = kept .. text end end
    yes(kept:find("name First", 1, true) and kept:find("name Second", 1, true), "both homes that were lost are there")
  end)

  test("a pet adopted after a loss is kept too, even if its only copy breaks", function()
    local disk = t.stand_ins.disk()
    adopt({ disk = disk }).tap("pet")
    for _, name in ipairs(ALL) do disk.files[name] = (disk.files[name] or ""):gsub("name %a+", "name First", 1) end
    start({ disk = disk }).tap("adopt")
    local last = newest(disk)
    disk.files[last] = disk.files[last]:gsub("name %a+", "name Second", 1)
    local game = start({ disk = disk })
    yes(game.has_said("[home] lost") and game.app.news, "the player hears that a pet is gone: " .. game.has_said("[home]"))
    same(game.app.screen.name, "adopt", "the screen")
    game.tap("adopt")
    game.tap("pet")
    local kept = ""
    for name, text in pairs(disk.files) do if name:find("broken") then kept = kept .. text end end
    yes(kept:find("name First", 1, true) and kept:find("name Second", 1, true), "both homes that were lost are there")
    yes(start({ disk = disk }).has_said("[home] fine"), "the next start is a usual one")
  end)

  test("an older copy goes on only under a new label that is on the disk", function()
    local disk = t.stand_ins.disk()
    local game = adopt({ disk = disk })
    for _ = 1, 3 do game.tap("pet") end
    local bad, good = newest(disk)
    disk.files[bad] = "rubbish"
    local old, before = disk.files["hand.txt"], files_of(disk)
    disk.refuses = "hand"
    local again = start({ disk = disk })
    yes(again.has_said("[home] older"), "one copy was damaged")
    again.tap("pet")
    yes(again.has_said("[save failed]") and again.app.news, "the player hears that it isn't saved")
    -- The broken copy has given way to one where the deeds are under the new label. The others stay, and the new deed
    -- isn't on the disk before the label.
    for _, name in ipairs({ good, "home-day.txt" }) do same(disk.files[name], before[name], name) end
    same(core.household.changes(start({ disk = on_disk(disk.files) }).app.household), 3, "the deeds on the disk")
    disk.refuses = nil
    again.tap("pet")
    local third = start({ disk = disk })
    yes(third.has_said("[home] fine"), "once there is room, it is saved")
    same(core.household.changes(third.app.household), core.household.changes(again.app.household), "the deeds")
    yes(third.app.household.hand == again.app.household.hand and third.app.household.hand ~= old, "the new label is on the disk")
  end)

  test("everything is damaged and there is no room to keep it: nothing is written over", function()
    local disk = t.stand_ins.disk()
    adopt({ disk = disk }).tap("pet")
    start({ disk = disk })
    for _, name in ipairs(ALL) do disk.files[name] = disk.files[name]:gsub("name %a+", "name Damaged", 1) end
    local before = files_of(disk)
    disk.refuses = "broken" -- the others are there already and need no more room
    local game = start({ disk = disk })
    yes(game.has_said("[home] lost"), "it says so")
    game.tap("adopt")
    yes(game.has_said("[save failed]") and game.app.news, "the player hears that the new home isn't saved")
    for _, name in ipairs(ALL) do same(disk.files[name], before[name], name) end
    disk.refuses = nil
    game.tap("pet")
    yes(game.has_said("[save]"), "once there is room, it is saved")
    yes(disk.files["home-broken.txt"]:find("name Damaged", 1, true), "and so is what was damaged")
    same(core.household.changes(start({ disk = disk }).app.household), core.household.changes(game.app.household), "the deeds after a restart")
  end)

  -- "Can't be read just now" is neither "there is none" nor "damaged": the next start may find it whole.
  for what, names in pairs({ ["everything"] = true, ["the two newest copies"] = { [SLOTS[1]] = true, [SLOTS[2]] = true } }) do
    test(what .. " can't be read just now: the player hears of it, and nothing is written", function()
      local disk = t.stand_ins.disk()
      local game = adopt({ disk = disk })
      game.pass(2 * DAY)
      for _ = 1, 3 do game.tap("pet") end
      yes(disk.files["home-day.txt"], "there is a copy from an earlier day")
      local before, writes = files_of(disk), disk.writes
      disk.blind = names
      local again = start({ disk = disk, clock = game.clock })
      yes(again.has_said("[home] unread"), "it says so: " .. again.has_said("[home]"))
      yes(again.has_said("[home]"):find("no answer", 1, true), "the log says why")
      same(again.app.screen.name, "notice", "the screen")
      yes(has_text(again.draw(), "start"), "the player hears what to do")
      again.pass(DAY, 10)
      again.app.press(400, 300)
      again.app.release(400, 300)
      again.app.key("return")
      again.app.back_in_front()
      same(disk.writes, writes, "the writes")
      for name, text in pairs(disk.files) do same(text, before[name], name) end

      disk.blind = nil
      again = start({ disk = disk, clock = game.clock })
      same(again.has_said("[home]"), "[home] fine ", "the next start")
      same(core.household.changes(again.app.household), core.household.changes(game.app.household), "the deeds")
    end)
  end

  for _, which in ipairs({ "newest", "older" }) do
    test("the " .. which .. " copy can't be read just now: the other is opened, and written over is only what a deed replaces", function()
      local disk = t.stand_ins.disk()
      local game = adopt({ disk = disk })
      for _ = 1, 4 do game.tap("pet") end
      local deeds, before = core.household.changes(game.app.household), files_of(disk)
      local last, other = newest(disk)
      local blind = which == "newest" and last or other
      disk.blind = { [blind] = true }
      local again = start({ disk = disk, clock = game.clock })
      yes(again.has_said("[home] older"), "it says so: " .. again.has_said("[home]"))
      local had = core.household.changes(again.app.household)
      same(had, which == "newest" and deeds - 1 or deeds, "the deeds in the other copy")
      for name, text in pairs(disk.files) do same(text, before[name], name .. ", before any deed") end

      disk.blind = nil
      again = start({ disk = disk, clock = game.clock })
      same(again.has_said("[home]"), "[home] fine ", "a start where it can be read again")
      same(core.household.changes(again.app.household), deeds, "the deeds there")

      disk.blind = { [blind] = true }
      again = start({ disk = disk, clock = game.clock })
      for _ = 1, 3 do again.tap("pet") end
      yes(not again.has_said("[save failed]"), "it saves: " .. tostring(again.has_said("[save failed]")))
      again = start({ disk = disk, clock = game.clock })
      same(again.has_said("[home]"), "[home] fine ", "the start after three deeds")
      same(core.household.changes(again.app.household), had + 3, "the deeds then")
    end)
  end

  test("the pet is only in a copy that can't be read just now: nobody is asked to adopt another", function()
    local disk = t.stand_ins.disk()
    adopt({ disk = disk })
    for _, name in ipairs(ALL) do disk.files[name] = "rubbish" end
    local game = start({ disk = disk }) -- a new home without a pet, twice
    game.tap("adopt")
    local last, before = newest(disk), files_of(disk)
    disk.blind = { [last] = true, ["home-day.txt"] = true }
    local again = start({ disk = disk, clock = game.clock })
    yes(again.has_said("[home] unread"), "it says so: " .. again.has_said("[home]"))
    same(again.app.screen.name, "notice", "the screen")
    for name, text in pairs(disk.files) do same(text, before[name], name) end
  end)

  test("a lost home that can't be read just now is not written over by the next one", function()
    local disk = t.stand_ins.disk()
    adopt({ disk = disk }).tap("pet")
    for _, name in ipairs(ALL) do disk.files[name] = (disk.files[name] or ""):gsub("name %a+", "name Second", 1) end
    local first = "copy 1 1 32\nfuzzbury\npet x name First\n"
    disk.files["home-broken.txt"], disk.blind = first, { ["home-broken.txt"] = true }
    local game = start({ disk = disk })
    yes(game.has_said("[home] lost"), "it says so: " .. game.has_said("[home]"))
    same(disk.files["home-broken.txt"], first, "home-broken.txt")
    yes(disk.files["home-broken-2.txt"]:find("name Second", 1, true), "the next one has a file of its own")
  end)

  test("no lost home finds a place while nothing can be read: it doesn't look for ever", function()
    local disk = t.stand_ins.disk()
    adopt({ disk = disk }).tap("pet")
    for _, name in ipairs(ALL) do disk.files[name] = (disk.files[name] or ""):gsub("name %a+", "name Bo", 1) end
    disk.blind = setmetatable({}, { __index = function(_, name) return name:find("broken") ~= nil end })
    local before = files_of(disk)
    local game = start({ disk = disk })
    yes(game.has_said("[home] lost"), "it says so: " .. game.has_said("[home]"))
    game.tap("adopt")
    yes(game.has_said("[save failed]") and game.app.news, "the player hears that the new home isn't saved")
    for _, name in ipairs(ALL) do same(disk.files[name], before[name], name) end
  end)

  test("LÖVE's part tells a file that can't be read from one that isn't there", function()
    love.graphics, love.audio = t.stand_ins.graphics(), t.stand_ins.audio()
    local disk = require("love2d.platform")(function() end, 0, function() end).disk
    yes(love.filesystem.write("home-a.txt", "there"), "it is there")
    local read = love.filesystem.read
    love.filesystem.read = function() return nil, "no answer" end
    local text, why = disk.read("home-a.txt")
    local none, nothing = disk.read("home-b.txt")
    love.filesystem.read = read
    same(text, nil, "what it reads")
    same(why, "no answer", "why it can't")
    same(none == nil and nothing, nil, "why there is no other")
    same(select("#", disk.read("home-a.txt")), 1, "what comes with a text")
  end)

  test("a write that arrives although the disk reports an error costs nothing", function()
    local disk = t.stand_ins.disk()
    local game = adopt({ disk = disk })
    game.pass(12 * HOUR)
    local coins = core.household.coins(game.app.household)
    disk.fails = "arrives"
    game.tap("feed")
    yes(game.has_said("[save failed]"), "it says so")
    disk.fails = nil
    local other = start({ disk = disk, clock = game.clock }) -- it opens what arrived
    game.tap("play")
    local now = core.household.coins(game.app.household)
    yes(now > coins + 2, "both deeds count: " .. coins .. " coins became " .. now)
    same(core.household.coins(start({ disk = disk, clock = game.clock }).app.household), now, "the coins after a restart")
    other.app.back_in_front()
    same(core.household.coins(other.app.household), now, "the coins in the other window")

    -- One write arrives with an error, and the next ones don't arrive at all.
    local deeds = core.household.changes(game.app.household)
    for _, how in ipairs({ "arrives", "full", "full" }) do
      disk.fails = how
      game.tap("pet")
    end
    disk.fails = nil
    game.tap("pet")
    same(core.household.changes(start({ disk = disk, clock = game.clock }).app.household), deeds + 4, "the deeds after several errors")
  end)

  test("one wrong digit in the first line doesn't pass an older copy off as the newest", function()
    for digit = 1, 9 do
      local disk = t.stand_ins.disk()
      local game = adopt({ disk = disk })
      for _ = 1, 3 do game.tap("pet") end
      local _, older = newest(disk)
      disk.files[older] = disk.files[older]:gsub("^copy %d", "copy " .. digit)
      local again = start({ disk = disk, clock = game.clock })
      same(core.household.changes(again.app.household), core.household.changes(game.app.household), "the deeds with a " .. digit)
    end
  end)

  test("the copy from an earlier day is renewed also in a game that is never closed", function()
    local disk = t.stand_ins.disk()
    local game = adopt({ disk = disk })
    local seen, times = nil, 0
    for _ = 1, 40 do
      game.pass(6 * HOUR)
      game.tap("pet")
      if disk.files["home-day.txt"] ~= seen then seen, times = disk.files["home-day.txt"], times + 1 end
    end
    yes(times >= 8 and times <= 11, "in ten days it was written " .. times .. " times")
  end)

  test("a disk that is full or stops halfway costs nothing but the last deed", function()
    for _, how in ipairs({ "full", "half" }) do
      local disk = t.stand_ins.disk()
      local game = adopt({ disk = disk })
      game.pass(9 * HOUR)
      game.tap("feed")
      local good = core.household.changes(game.app.household)
      disk.fails = how
      game.tap("play")
      game.tap("nap")
      yes(game.has_said("[save failed]"), "it says so when the disk is " .. how)
      yes(game.app.news, "the player hears of it")
      disk.fails = nil
      local copy = t.stand_ins.disk()
      for name, text in pairs(disk.files) do copy.files[name] = text end
      local again = start({ disk = copy, clock = game.clock })
      same(core.household.changes(again.app.household), good, "the deeds that are left when the disk was " .. how)
      -- And once there is space again, everything is saved.
      game.tap("wash")
      local later = start({ disk = disk, clock = game.clock })
      same(core.household.changes(later.app.household), good + 3, "the deeds once it saves again")
    end
  end)

  test("two windows with the same home: nobody's deeds get lost", function()
    local disk = t.stand_ins.disk()
    local one = adopt({ disk = disk })
    local two = start({ disk = disk, clock = one.clock })
    one.pass(9 * HOUR)
    two.pass(9 * HOUR)
    one.tap("feed")
    two.app.back_in_front()
    same(core.household.changes(two.app.household), core.household.changes(one.app.household), "what the second one knows")
    two.tap("play")
    one.tap("wash") -- without coming to the front first: it has to notice while saving
    local saved = start({ disk = disk, clock = one.clock })
    yes(saved.app.pet.fun >= two.app.pet.fun, "what the second window did is still there")
  end)

  test("only what is on the disk may be sent, and only with a clock that is set", function()
    local disk = t.stand_ins.disk()
    local saving = require("game.saving")(core, disk, love.math.random)
    local home = saving.open(0)
    same(saving.sendable(40000000), nil, "what may be sent before the first save")
    core.household.adopt(home, { species = "dog", coat = "honey", personality = "calm", name = "Bo" }, 40000000, love.math.random)
    disk.fails = "full"
    saving.write(home, 40000000)
    same(saving.sendable(40000000), nil, "what may be sent when it isn't on the disk")
    disk.fails = nil
    yes(saving.write(home, 40000000), "it saves")
    same(saving.sendable(40000000), nil, "what may be sent before the cloud was asked")
    same(select(2, saving.arrived(home, nil, 0, 1000)), "no clock", "asking with a clock from 1 January 2026")
    yes(saving.arrived(home, nil, 0, 40000000), "there is nothing in the cloud yet")
    same(saving.sendable(40000000), core.save.write(home), "what may be sent then")
    same(saving.sendable(1000), nil, "what may be sent with a clock from 1 January 2026")
  end)

  -- ---- A cloud ----

  -- A device with its own disk. `talk` asks the cloud and sends until the cloud has it all; without a connection
  -- the game goes on alone.
  local NOW = 40000000
  local function device(cloud, disk)
    local one = { disk = disk or t.stand_ins.disk(), clock = NOW }
    function one.start()
      one.saving = require("game.saving")(core, one.disk, love.math.random)
      one.home, one.state = one.saving.open(one.clock)
      one.asked = false
      return one
    end
    local function save()
      local fine, why = one.saving.write(one.home, one.clock)
      if not fine then error("not saved: " .. tostring(why)) end
      if one.disk.store and not one.slow then one.disk.store() end
    end
    function one.adopt()
      core.household.adopt(one.home, { species = "dog", coat = "honey", personality = "calm", name = "Bo" }, one.clock, love.math.random)
      save()
      return one
    end
    function one.earn(coins) core.household.earn(one.home, coins) save() return one end
    function one.feed()
      one.clock = one.clock + 9 * HOUR
      local _, p = next(one.home.pets)
      core.pet.step(p, one.clock, love.math.random)
      yes(core.household.care(one.home, p, "feed"), "it was hungry")
      save()
      return one
    end
    function one.talk()
      if not one.asked then
        local fine, why, more = one.saving.arrived(one.home, cloud.text, cloud.number, one.clock)
        if not fine then error("the cloud's save was refused: " .. why .. " " .. tostring(more)) end
        one.asked = true
        if one.disk.store and not one.slow then one.disk.store() end
      end
      for _ = 1, 9 do
        local text, base = one.saving.sendable(one.clock)
        if not text and one.disk.store and not one.slow then
          one.disk.store()
          text, base = one.saving.sendable(one.clock)
        end
        if not text then return one end
        if cloud.text and core.household.knows(core.save.read(cloud.text), core.save.read(text)) and base == cloud.number then return one end
        if cloud.put(text, base) then one.saving.stored(cloud.number)
        else yes(one.saving.arrived(one.home, cloud.text, cloud.number, one.clock), "the newest save arrives") end
      end
      error("it never comes to an end")
    end
    function one.coins() return core.household.coins(one.home) end
    function one.hands() return #require("core.plain").keys(one.home.hands) end
    return one.start()
  end
  -- Everybody has the same, in the end also a device that has only just joined.
  local function all_have(cloud, coins, deeds, ...)
    local all = { ... }
    for _ = 1, 2 do for _, one in ipairs(all) do one.start().talk() end end
    all[#all + 1] = device(cloud).talk()
    for i, one in ipairs(all) do
      same(one.coins(), coins, "coins on device " .. i)
      same(core.household.changes(one.home), deeds, "deeds on device " .. i)
    end
    same(core.household.coins(core.save.read(cloud.text)), coins, "coins in the cloud")
  end

  -- The game ends after so many more writes; what it would have written after that never arrives.
  local function ends_after(writes, one, what)
    local write, left = one.disk.write, writes
    one.disk.write = function(name, text)
      left = left - 1
      if left < 0 then error("the end") end
      return write(name, text)
    end
    local fine, why = pcall(what)
    yes(fine or tostring(why):find("the end"), tostring(why))
    one.disk.write = write
    return not fine
  end

  test("a folder comes back from a backup: every deed counts, in the cloud and on each device", function()
    for offline = 0, 3 do -- so many times the game is opened and closed again before it gets a connection
      local cloud = t.stand_ins.cloud()
      local one = device(cloud).adopt().earn(20).talk()
      local hand, backup = one.home.hand, files_of(one.disk)
      one.start().earn(7).talk() -- the cloud has 27
      one.disk.files = files_of({ files = backup })
      one.start()
      same(one.coins(), 20, "the coins in the backup")
      for _ = 1, offline do one.earn(3).start() end
      one.earn(3)
      same(one.home.hand, hand, "until it hears of the cloud it goes on as before: the label")
      all_have(cloud, 30 + 3 * offline, 4 + offline, one)
      yes(one.home.hand ~= hand and one.hands() == 2, "one new label, not " .. one.hands() .. " in all")
      same(one.disk.files["hand.txt"], one.home.hand, "the label on the disk")
      -- It closes before anything is sent, so the note is still about the old label.
      one.disk.files = files_of({ files = backup })
      one.start()
      yes(one.saving.arrived(one.home, cloud.text, cloud.number, one.clock), "it hears of the cloud")
      for _ = 1, 3 do one.start().earn(1) end
      all_have(cloud, 33 + 3 * offline, 7 + offline, one)
      same(one.hands(), 3, "one more label for one more backup, and labels in all")
      -- And from then on nothing is special any more.
      for _ = 1, 3 do one.start().earn(1).talk() end
      same(one.hands(), 3, "labels after three more starts")
    end
  end)

  test("a folder from before the first talk with a cloud comes back: every deed counts, too", function()
    for starts = 1, 4 do -- without a connection
      local cloud = t.stand_ins.cloud()
      local one = device(cloud).adopt().earn(50)
      one.disk.files["cloud.txt"] = nil -- the first game had none
      local backup = files_of(one.disk)
      one.start().earn(10).start().earn(20).talk() -- the cloud has 80
      one.disk.files = files_of({ files = backup })
      for _ = 1, starts do one.start().earn(3) end
      all_have(cloud, 80 + 3 * starts, 4 + starts, one)

      cloud = t.stand_ins.cloud()
      one = device(cloud, on_disk(backup))
      local two = device(cloud, on_disk(backup)) -- the folder was copied to a second PC
      for _ = 1, starts do
        one.start().earn(10)
        two.start().earn(3)
      end
      all_have(cloud, 50 + 13 * starts, 2 + 2 * starts, one, two)
    end
  end)

  test("a backup from between a new label and the first save that goes out under it", function()
    local cloud = t.stand_ins.cloud()
    local one = device(cloud).adopt().earn(50).talk()
    local backup = files_of(one.disk)
    one.start().earn(10).talk() -- the cloud has 60
    one.disk.files = backup
    one.start().earn(3)
    yes(one.saving.arrived(one.home, cloud.text, cloud.number, one.clock), "it hears of the cloud, and gets a new label")
    one.start()
    backup = files_of(one.disk)
    one.earn(5).talk() -- the cloud has 68
    one.disk.files = backup
    one.start().earn(1).start().earn(1)
    all_have(cloud, 70, 7, one)
  end)

  test("a folder comes back, and one of its copies breaks before the cloud is asked: every deed that is left counts", function()
    for _, broken in ipairs(SLOTS) do
      for writes = 0, 9 do -- so many arrive at the next start, and then the game ends
        local cloud = t.stand_ins.cloud()
        local one = device(cloud).adopt().earn(50).talk()
        local backup = files_of(one.disk)
        one.start().earn(10).earn(10).earn(10).talk() -- the cloud has 80
        one.disk.files = backup
        one.start().earn(3).start().earn(3).earn(3)
        one.disk.files[broken] = "rubbish"
        local ended = ends_after(writes, one, one.start)
        one.start()
        local left = one.coins() - 50
        yes(left >= 6, "at most the last deed is gone with the copy, and not " .. 9 - left .. " coins")
        if ended then one.earn(3).start() left = left + 3 end
        all_have(cloud, 80 + left, 5 + left / 3, one)
      end
    end
  end)

  test("an older copy with nothing that has to go under the new label: nothing is written before the label is", function()
    local one = device(t.stand_ins.cloud()).adopt().earn(20).talk()
    one.disk.files[newest(one.disk)] = "rubbish"
    local before = files_of(one.disk)
    one.disk.refuses = "hand"
    same(one.start().state, "older", "the start")
    yes(not pcall(one.earn, 5), "it isn't saved")
    for _, name in ipairs(ALL) do same(one.disk.files[name], before[name], name) end
  end)

  test("two windows: one hears that the other has sent something", function()
    for _, first in ipairs({ "talks", "earns" }) do
      for alone = 1, 2 do -- starts without a connection before that
        local cloud = t.stand_ins.cloud()
        local one = device(cloud).adopt().earn(20).start()
        if alone == 2 then one.earn(20).start() end
        local two = device(cloud, one.disk)
        one.talk() -- while the cloud is empty, this writes no home that the other window would notice
        if first == "talks" then two.talk() end
        two.earn(5)
        all_have(cloud, 5 + 20 * alone, 2 + alone, two)
        same(two.hands(), 1, "labels after " .. alone .. " starts alone, when the other window first " .. first)
      end
    end
    -- The answer comes when the other window has sent more.
    local cloud = t.stand_ins.cloud()
    local one = device(cloud).adopt().earn(20).talk().earn(5)
    yes(cloud.put(one.saving.sendable(one.clock)), "it goes out")
    local late, two = cloud.number, device(cloud, one.disk).talk().earn(5).talk()
    one.saving.stored(late)
    all_have(cloud, 30, 4, two)
    same(two.hands(), 1, "labels after an answer that came late")
  end)

  test("a folder is copied to a second PC, and that has sent more than the first one, where the game still runs", function()
    local cloud = t.stand_ins.cloud()
    local one = device(cloud).adopt().earn(20).talk().start().earn(5).start().talk()
    local two = device(cloud, on_disk(one.disk.files)).earn(3).earn(3).talk()
    one.earn(10).talk()
    all_have(cloud, 41, 6, one, two)
  end)

  test("two PCs with one copied folder, used by turns: every deed counts", function()
    for _, copied in ipairs({ "while the game is closed", "while it is open on the first PC", "and the last question gets no further",
      "and the last deeds come while a save is under way" }) do
      for starts = 1, 2 do
        local cloud = t.stand_ins.cloud()
        local one = device(cloud).adopt().earn(20).talk()
        local two = device(cloud, on_disk(one.disk.files))
        if copied ~= "while it is open on the first PC" then one.start() end
        one.talk()
        if copied == "and the last deeds come while a save is under way" then
          yes(one.saving.arrived(one.home, cloud.text, cloud.number, one.clock) and one.saving.sendable(one.clock), "it sends")
          one.earn(5).earn(5)
          one.saving.stored(cloud.number)
        else one.earn(5).earn(5) end -- its connection is gone; then it is closed
        if starts == 2 then one.start().earn(5) end
        if copied == "and the last question gets no further" then
          one.start()
          yes(one.saving.arrived(one.home, cloud.text, cloud.number, one.clock), "it hears of the cloud, and can't send")
        end
        two.talk()
        for _ = 1, 3 do two.earn(7).talk() end -- closed, too
        all_have(cloud, 46 + 5 * starts, 6 + starts, one, two)
      end
    end
  end)

  test("a backup from after an evening with a connection: nothing counts twice", function()
    local cloud = t.stand_ins.cloud()
    local one = device(cloud).adopt().earn(20).talk()
    for _ = 1, 3 do
      one.earn(5)
      yes(cloud.put(one.saving.sendable(one.clock)), "it goes out at once")
      one.saving.stored(cloud.number)
    end
    local backup = files_of(one.disk) -- it was closed right after the last answer
    one.start().earn(30).talk() -- the cloud has 65
    one.disk.files = backup
    one.start().earn(1).start().earn(1)
    all_have(cloud, 67, 8, one)
    -- Or before the last answer. Then the next question tells the same.
    one.earn(5)
    yes(cloud.put(one.saving.sendable(one.clock)), "it goes out, and no answer comes")
    one.start().talk()
    backup = files_of(one.disk)
    one.start().earn(30).talk()
    one.disk.files = backup
    one.start().earn(1)
    all_have(cloud, 103, 11, one)
  end)

  test("only the save comes back, and the note says that more went out than the cloud has answered for", function()
    local cloud = t.stand_ins.cloud()
    local one = device(cloud).adopt().earn(20).talk()
    local backup = files_of(one.disk)
    one.earn(30)
    yes(cloud.put(one.saving.sendable(one.clock)), "it goes out, and no answer comes")
    for _, name in ipairs(ALL) do one.disk.files[name] = backup[name] end
    one.start().earn(1)
    all_have(cloud, 51, 4, one)
  end)

  test("one write of cloud.txt goes wrong after only the save came back: every deed counts", function()
    for _, how in ipairs({ "refused", "emptied", "half", "it arrives all the same" }) do
      for starts = 0, 1 do
        local cloud = t.stand_ins.cloud()
        local one = device(cloud).adopt().earn(20).talk()
        local backup = files_of(one.disk)
        one.start().earn(30).earn(30).earn(30).talk() -- the cloud has 110
        for _, name in ipairs(ALL) do one.disk.files[name] = backup[name] end
        one.start()
        local write, wrong = one.disk.write, 0
        one.disk.write = function(name, text)
          if name ~= "cloud.txt" or wrong > 0 then return write(name, text) end
          wrong = wrong + 1
          if how ~= "refused" then
            one.disk.files[name] = how == "emptied" and "" or how == "half" and text:sub(1, math.floor(#text / 2)) or text
          end
          return nil, "no space left"
        end
        for _ = 1, 4 do one.earn(1) end
        same(wrong, 1, how .. ": writes that went wrong")
        if starts == 0 then one.talk() end
        local fine, why = pcall(all_have, cloud, 114, 9, one)
        if not fine then error(how .. ": " .. why) end
      end
    end
  end)

  test("a note from another line of the same label: no coins below 0, and every home is saved", function()
    for _, more in ipairs({ "coins", "meals", "coins, and all was sent" }) do
      local cloud = t.stand_ins.cloud()
      local one = device(cloud).adopt().feed().earn(5).talk()
      local backup = files_of(one.disk)
      local hand = one.home.hand
      one.start().talk()
      if more == "meals" then one.feed() else one.earn(100) end
      if more == "coins, and all was sent" then one.talk() end
      one.start().earn(1)
      local note = one.disk.files["cloud.txt"]
      yes(note:find("fuzzbury", 1, true), "the home of the other line is in its note")
      if more ~= "coins, and all was sent" then one.talk() end
      -- As when a program that keeps two folders alike has mixed their files.
      one.disk.files = backup
      one.start().earn(1).earn(1).earn(1)
      one.disk.files["cloud.txt"] = note
      one.start()
      same(one.state, "fine", more .. ": the home")
      local before = one.coins()
      one.talk().earn(1).start().talk().earn(1)
      yes(one.coins() >= before + 2, more .. ": " .. before .. " coins became " .. one.coins())
      yes(one.home.hand ~= hand, more .. ": two lines can't go on under one label")
      for _, hand in pairs(one.home.hands) do yes(hand.deeds >= 0 and hand.earned >= 0 and hand.spent >= 0, more .. ": a count is below 0") end
      same(device(cloud).talk().start().state, "fine", more .. ": the home on a new device")
    end
  end)

  test("without any cloud: whatever is the matter with cloud.txt, the home opens and is saved", function()
    local other = device(t.stand_ins.cloud()).adopt().earn(9)
    local function first(label) return "sent " .. label .. " " end
    local WHAT = {
      nothing = function() end,
      ["no room for it"] = function(disk) disk.refuses = "cloud" end,
      ["it can't be read back"] = function(disk)
        local read = disk.read
        disk.read = function(name) if name ~= "cloud.txt" then return read(name) end end
      end,
    }
    local home = core.save.write(other.home)
    for what, note in pairs({
      empty = function() return "" end, rubbish = function() return "\0\1%s%d\n\n" end, ["very long"] = function() return ("x"):rep(200000) end,
      ["somebody else's"] = function() return first("otherone") .. "3\n" .. home end,
      ["another home"] = function(label) return first(label) .. "0\n" .. home end,
      ["another home, and a number"] = function(label) return first(label) .. "2\n" .. home end,
      ["a high number"] = function(label) return first(label) .. "99\n" end,
      ["a number too long"] = function(label) return first(label) .. ("9"):rep(400) .. "\n" .. home end,
      ["half a home"] = function(label) return first(label) .. "1\n" .. home:sub(1, 90) end,
      ["a home of a newer game"] = function(label) return first(label) .. "1\n" .. home:gsub("^fuzzbury %d+", "fuzzbury 99") end,
    }) do
      WHAT[what] = function(disk) disk.files["cloud.txt"] = note(disk.files["hand.txt"]) end
    end
    for what, happens in pairs(WHAT) do
      local one = device(t.stand_ins.cloud()).adopt().earn(5)
      happens(one.disk)
      for i = 1, 3 do
        one.start()
        same(one.state .. " " .. one.coins(), "fine " .. 4 + i, what .. ": the home at start " .. i)
        one.earn(1)
      end
      same(core.household.changes(one.start().home), 5, what .. ": the deeds")
    end
  end)

  test("a folder comes back, and the pet is fed there: its meals count too", function()
    local cloud = t.stand_ins.cloud()
    local one = device(cloud).adopt().feed().talk()
    local backup, before = files_of(one.disk), one.coins()
    local there = one.start().feed().talk().coins()
    one.disk.files = backup
    local here = one.start().feed().coins()
    yes(there > before and here > before, "each meal pays something")
    all_have(cloud, there + here - before, 4, one)
  end)

  test("only the save comes back, or only this device's own files", function()
    local OWN = { "hand.txt", "cloud.txt" }
    for _, back in ipairs({ "the save", "the save, and all was sent", "a new device's save", "its own files", "the label", "the note" }) do -- the others stay
      local cloud = t.stand_ins.cloud()
      local one = device(cloud).adopt().earn(20).talk()
      local backup = files_of(one.disk)
      one.start().earn(7).talk().start().earn(100)
      local lost = 100 -- never in the cloud, so it is gone with the save
      if back == "the save, and all was sent" then
        one.talk()
        lost = 0
      end
      local function own(name) return name == OWN[1] or name == OWN[2] end
      if back == "its own files" or back == "the label" or back == "the note" then
        for name, text in pairs(backup) do
          if own(name) and not (back == "the label" and name == OWN[2]) and not (back == "the note" and name == OWN[1]) then one.disk.files[name] = text end
        end
        lost = 0
      else -- a save
        for name in pairs(one.disk.files) do
          if not own(name) then one.disk.files[name] = backup[name] elseif back == "a new device's save" then one.disk.files[name] = nil end
        end
      end
      one.start().earn(3)
      local coins, deeds = 130 - lost, lost > 0 and 4 or 5
      -- The note is from before the 7 went out. Two deeds since then, and one more in the cloud: that looks just like a
      -- folder that came back and went on, so all since then moves to a new label, and the 7 count twice.
      if back == "its own files" or back == "the note" then coins, deeds = coins + 7, deeds + 1 end
      local fine, why = pcall(all_have, cloud, coins, deeds, one)
      if not fine then error(back .. ": " .. why) end
    end
  end)

  test("a backup made while the game went on: its note is newer than its home", function()
    local cloud = t.stand_ins.cloud()
    local one = device(cloud).adopt().earn(20).talk()
    local home = files_of(one.disk)
    one.earn(1).start().earn(2)
    local note = one.disk.files["cloud.txt"]
    one.start().earn(4).talk() -- the cloud has 27
    one.disk.files = home
    one.disk.files["cloud.txt"] = note
    one.start().earn(3).earn(3)
    all_have(cloud, 33, 7, one)
  end)

  test("the note about the cloud is damaged or gone: at worst a new label, and only one", function()
    local DAMAGES = {
      empty = function() return "" end, rubbish = function() return "rubbish" end, gone = function() return nil end,
      ["too high"] = function(text) return (text:gsub("%d+\n", "9\n", 1)) end,
      ["too low"] = function(text) return (text:gsub("%d+\n", "1\n", 1)) end,
      ["cut off"] = function(text) return text:sub(1, -2) end,
    }
    for how, damage in pairs(DAMAGES) do
      local cloud = t.stand_ins.cloud()
      local one = device(cloud).adopt().earn(20).talk()
      yes(one.disk.files["cloud.txt"]:find("^sent %w+ 2\nfuzzbury "), "the note: " .. one.disk.files["cloud.txt"])
      one.disk.files["cloud.txt"] = damage(one.disk.files["cloud.txt"])
      for _ = 1, 3 do one.start().earn(5) end
      for _ = 1, 3 do one.start().talk().earn(1).talk() end
      local fine, why = pcall(all_have, cloud, 38, 8, one)
      if not fine then error(how .. ": " .. why) end
      yes(one.hands() <= 2, how .. ": there are " .. one.hands() .. " labels")
    end
  end)

  test("the web page is killed before the browser has stored a deed: it isn't in the cloud either", function()
    local cloud = t.stand_ins.cloud()
    local one = device(cloud, t.stand_ins.disk().like_the_web()).adopt().earn(20).talk()
    local hand = one.home.hand
    local function sent() return core.household.coins(core.save.read(cloud.text)) end
    one.slow = true
    one.earn(50).talk()
    same(sent(), 20, "the coins in the cloud while the browser hasn't stored the deed")
    one.disk.kill()
    one.start().earn(7)
    same(one.coins(), 27, "the coins after the page was killed")
    one.disk.store()
    one.talk()
    same(sent(), 20, "the coins in the cloud while the browser hasn't stored the note about it")
    one.disk.kill()
    one.slow = false
    one.start().talk().earn(3)
    one.disk.store()
    same(one.saving.sendable(one.clock), nil, "what may be sent while only the note isn't stored")
    one.disk.store()
    yes(one.saving.sendable(one.clock), "once it is, the save may go")
    all_have(cloud, 30, 4, one)
    same(one.home.hand, hand, "a label for good: nothing was forgotten that anybody knew")
  end)

  test("an answer that never came, and an end between any two writes, cost nothing and double nothing", function()
    for writes = 0, 9 do
      local cloud = t.stand_ins.cloud()
      local one = device(cloud).adopt().earn(20).talk()
      local backup = files_of(one.disk)
      one.start().earn(7).talk()
      one.disk.files = backup
      one.start().earn(3).start().earn(4)
      ends_after(writes, one, one.talk)
      one.start().earn(1)
      all_have(cloud, 35, 6, one)
    end
    -- The cloud has stored it, and this device doesn't hear of it; meanwhile another one goes on.
    local cloud = t.stand_ins.cloud()
    local one, two = device(cloud).adopt().earn(20).talk(), device(cloud).talk()
    one.start().talk().earn(7)
    cloud.put(one.saving.sendable(one.clock))
    two.start().talk().earn(2).talk()
    one.start().earn(3)
    all_have(cloud, 32, 5, one, two)
    same(one.hands(), 2, "labels: nobody had forgotten anything")
    -- The answer comes after the home was opened anew, as when another window has saved.
    one.start().talk().earn(4)
    cloud.put(one.saving.sendable(one.clock))
    one.home, one.asked = one.saving.open(one.clock), false
    one.saving.stored(cloud.number)
    same(one.saving.sendable(one.clock), nil, "what may be sent before the cloud was asked again")
    one.earn(1).talk()
    -- The answer comes after the cloud was asked again, and somebody else has sent something in between.
    one.earn(1)
    cloud.put(one.saving.sendable(one.clock))
    local late = cloud.number
    two.start().earn(1).talk()
    yes(one.saving.arrived(one.home, cloud.text, cloud.number, one.clock), "it asks again")
    one.saving.stored(late)
    same(select(2, one.saving.sendable(one.clock)), cloud.number, "the number of the cloud's save that is in ours")
    all_have(cloud, 39, 9, one, two)
  end)

  test("no room for what the cloud has: the home without it never takes its place there", function()
    local cloud = t.stand_ins.cloud()
    local one, two = device(cloud).adopt().earn(20).talk(), device(cloud).talk()
    one.start().talk()
    two.start().earn(2).talk()
    one.earn(3)
    yes(not cloud.put(one.saving.sendable(one.clock)), "the cloud has a newer save")
    one.disk.fails = "full"
    yes(not one.saving.arrived(one.home, cloud.text, cloud.number, one.clock), "there is no room for it")
    yes(not cloud.put(one.saving.sendable(one.clock)), "what is on the disk is still refused")
    one.disk.fails = nil
    all_have(cloud, 25, 4, one, two)
  end)

  test("three devices, 200 lives by chance with backups and broken copies: no deed is lost, none counts twice", function()
    local went_back, unsure, labels, broken = 0, 0, 0, 0
    for life = 1, 200 do
      love.math.setRandomSeed(life)
      local chance = love.math.random
      local cloud = t.stand_ins.cloud()
      -- What each device has done and still knows (`did`, and `in_copy` for each of its two files), and what the
      -- cloud has heard of: the numbers of the deeds.
      local coins, known, sure = {}, {}, true
      local function copy(list) return { unpack(list) } end
      local devices = {}
      for i = 1, 3 do
        devices[i] = device(cloud, i == 3 and t.stand_ins.disk().like_the_web() or nil)
        devices[i].did, devices[i].in_copy = {}, {}
        if i == 1 then devices[i].adopt() end
        devices[i].first_game = chance(2) == 1
      end
      -- Some still have the first game, which knew nothing of a cloud and wrote no cloud.txt.
      local function update(one)
        if one.first_game then
          one.first_game = false
          one.start()
        end
      end
      local function talk(one)
        update(one)
        one.talk()
        for _, deed in ipairs(one.did) do known[deed] = true end
      end
      if chance(2) == 1 then for _, one in ipairs(devices) do talk(one) end end -- else each one some day
      for _ = 1, 40 do
        local one, dice = devices[chance(3)], chance(13)
        if one.first_game then one.disk.files["cloud.txt"] = nil end
        for _, slot in ipairs(SLOTS) do
          local text, last = one.disk.files[slot], one.in_copy[slot]
          if text and not (last and last.text == text) then one.in_copy[slot] = { text = text, did = copy(one.did) } end
        end
        if dice <= 5 then
          coins[#coins + 1] = chance(9)
          one.earn(coins[#coins])
          one.did[#one.did + 1] = #coins
        elseif dice <= 8 then talk(one)
        elseif dice <= 10 then
          if chance(3) == 1 then update(one) end
          one.start()
        elseif dice == 11 then
          one.backup, one.did_then = files_of(one.disk), copy(one.did)
          one.in_copy_then = files_of({ files = one.in_copy })
        elseif dice == 12 and one.backup then
          one.disk.files, one.did = files_of({ files = one.backup }), copy(one.did_then)
          one.in_copy = files_of({ files = one.in_copy_then })
          if one.disk.store then one.disk.store() end
          one.start()
          -- Made after a start without a connection: nobody can tell whether the folder came back before or after that.
          local start = core.save.read(string.match(one.backup["cloud.txt"] or "", "\n(.*)$"))
          if start and core.household.changes(start) < core.household.changes(one.home) then sure = false end
          went_back = went_back + 1
        elseif dice == 13 and one.disk.files[SLOTS[1]] and one.disk.files[SLOTS[2]] then
          local bad = chance(2)
          one.disk.files[SLOTS[bad]] = "rubbish"
          if one.disk.store then one.disk.store() end
          one.did = copy(one.in_copy[SLOTS[3 - bad]].did)
          one.start()
          broken = broken + 1
        end
      end
      for _, one in ipairs(devices) do talk(one) end
      local all, deeds = 0, 1 -- the adoption
      for deed in pairs(known) do all, deeds = all + coins[deed], deeds + 1 end
      for _, one in ipairs(devices) do one.start().talk() end
      for i, one in ipairs(devices) do
        local got = one.coins()
        if got ~= all or core.household.changes(one.home) ~= deeds then
          if sure or got < all then error("life " .. life .. ", device " .. i .. ": " .. got .. " coins instead of " .. all) end
          if i == 1 then unsure = unsure + 1 end
        end
      end
      labels = labels + devices[1].hands() - 3
    end
    yes(went_back > 200 and broken > 200, "only " .. went_back .. " backups came back, and " .. broken .. " copies broke")
    t.note("200 lives with a cloud: %d backups came back, %d copies broke, %d more labels, a deed too many in %d lives", went_back, broken, labels, unsure)
  end)

  -- ---- Screens, touch and keys ----

  local SCREENS = {
    { 1080, 1920, 6 }, { 1170, 2532, 7 }, { 2532, 1170, 7 }, { 750, 1334, 4 }, { 480, 320, 2 }, { 320, 480, 2 }, { 1920, 1080, 6 },
    { 3840, 2160, 13 }, { 1280, 800, 5 }, { 2048, 1536, 8 }, { 1536, 2048, 8 }, { 960, 640, 4 }, { 800, 800, 3 }, { 1000, 1000, 4 },
    { 240, 232, 1 }, { 344, 882, 2 }, { 1080, 2520, 6 },
  }
  test("every screen: whole numbers, the stage whole, the buttons inside and apart", function()
    local game = adopt()
    game.app.pet.poops = 3
    for _, size in ipairs(SCREENS) do
      for _, notch in ipairs({ 0, 100 }) do
        local w, h = size[1], size[2]
        if notch == 0 or math.min(w, h) >= 1000 then
          local safe = notch > 0 and (w > h and { x = notch, y = 0, w = w - notch, h = h } or { x = 0, y = notch, w = w, h = h - notch }) or nil
          game.app.resize(w, h, safe)
          local view, name = game.app.view, w .. "x" .. h .. (safe and " with a notch" or "")
          if not safe then same(view.scale, size[3], "the scale on " .. name) end
          local function inside(box, what)
            local x, y = view.left + box.x * view.scale, view.top + box.y * view.scale
            local slack = view.scale -- the last pixel may stick out
            yes(x >= (safe and safe.x or 0) - slack and y >= (safe and safe.y or 0) - slack and x + box.w * view.scale <= w + slack
              and y + box.h * view.scale <= h + slack, what .. " is on the screen of " .. name)
          end
          inside(view.stage, "the stage")
          yes(view.w * view.scale >= (safe and safe.w or w), "the picture fills " .. name)
          yes(view.window.from_x + view.window.w <= 240 and view.window.from_y + view.window.h <= 320, "the window lies in the room on " .. name)
          local spots = game.app.screen.spots()
          for i, a in ipairs(spots) do
            if not a.id:find("radio") then inside(a, a.id) end
            for k = i + 1, #spots do
              local b = spots[k]
              if core.numbers.cares[a.id] and core.numbers.cares[b.id] then
                yes(a.x + a.w <= b.x or b.x + b.w <= a.x or a.y + a.h <= b.y or b.y + b.h <= a.y, a.id .. " and " .. b.id .. " are apart on " .. name)
              end
            end
          end
          game.app.tell(game.app.words("save_older")) -- the longest there is
          for _, one in ipairs(game.draw().texts) do yes(not one.covered, "'" .. one.text .. "' is not painted over on " .. name) end
          game.app.card("name", "Bo", function() end)
          for _, spot in ipairs(game.app.screen.spots()) do inside(spot, spot.id) end
          game.draw()
          game.app.close_card()
          game.app.card("settings")
          for _, spot in ipairs(game.app.screen.spots()) do inside(spot, spot.id) end
          game.draw()
          game.app.close_card()
        end
      end
    end
  end)

  test("thumbs: beside a button, slipping off it, and stroking", function()
    local game = adopt()
    local app, view = game.app, game.app.view
    local function deeds() return core.household.changes(app.household) end
    local function at(x, y) return view.left + x * view.scale, view.top + y * view.scale end
    game.pass(12 * HOUR)
    local feed = game.spot("feed")
    local before = deeds()
    app.press(at(feed.x - 3, feed.y + 10))
    app.release(at(feed.x - 9, feed.y + 10))
    same(deeds(), before + 1, "deeds after a tap that missed a little")
    app.press(at(feed.x + 5, feed.y + 10))
    app.release(at(feed.x - 80, feed.y + 10))
    same(deeds(), before + 1, "deeds after a finger that went away")
    local pet = game.spot("pet")
    local x, y = pet.x + pet.w / 2, pet.y + pet.h / 2
    app.press(at(x, y))
    for i = 1, 20 do app.move(at(x + (i % 2) * 10, y)) end
    app.release(at(x, y))
    yes(deeds() >= before + 4, "a long stroke counts more than once")
  end)

  test("the keyboard alone is enough", function()
    local game = start()
    local app = game.app
    local function go(id)
      for _ = 1, 40 do
        if app.touch.focus == id then return end
        local from, to = game.spot(app.touch.focus), game.spot(id)
        local dx = from and (to.x + to.w / 2) - (from.x + from.w / 2) or 0
        local dy = from and (to.y + to.h / 2) - (from.y + from.h / 2) or 1
        app.key(math.abs(dx) > math.abs(dy) and (dx > 0 and "right" or "left") or (dy > 0 and "down" or "up"))
      end
      error("the arrow keys never got to " .. id)
    end
    go("name")
    app.key("return")
    same(app.screen.name, "name", "the screen")
    for _ = 1, 12 do app.key("backspace") end
    app.text("Zo")
    -- The space bar presses the key that the arrows are on, and types nothing by itself.
    go("key w")
    app.key("space")
    app.text(" ")
    yes(has_text(game.draw(), "zow"), "one letter more")
    app.key("backspace")
    app.text("ë")
    go("done")
    app.key("return")
    go("adopt")
    app.key("return")
    same(app.pet.name, "Zoë", "the name")
    game.draw()
    game.pass(12 * HOUR)
    for _, what in ipairs({ "wash", "feed" }) do
      go(what)
      app.key("space")
      same(app.actor.act.name, what, "what the pet shows")
    end
    go("settings")
    app.tell("something new")
    app.key("return")
    same(app.screen.name, "settings", "the screen")
    game.pass(20, 400)
    for _, one in ipairs(game.draw().texts) do
      if one.text == "settings" or one.text == "sounds" then yes(not one.covered, "no message lies on the card") end
    end
    yes(app.news, "it waits until the card is closed")
    app.key("escape")
    same(app.screen.name, "home", "the screen after escape")
    app.key("escape")
    same(app.screen.name, "home", "the screen after another escape")
  end)

  test("back closes what is open, and says when nothing is", function()
    local game = adopt()
    game.tap("settings")
    game.tap("rename")
    same(game.app.key("escape"), true, "what back says on a card")
    same(game.app.screen.name, "home", "the screen")
    same(game.app.key("escape"), false, "what back says at home")
    same(start().app.key("escape"), false, "what back says while nobody has moved in")
  end)

  test("it says where everything is", function()
    local game = start()
    local app = game.app
    app.resize(540, 1200, { x = 0, y = 60, w = 540, h = 1140 })
    local function touch(screen, id)
      game.pass(0)
      local line
      for _, each in ipairs(game.said) do if each:find("[spots] " .. screen .. " ", 1, true) == 1 then line = each end end
      yes(line, "it says where things are on the screen " .. screen)
      local x, y = line:match(" " .. id .. "=(%d+),(%d+)")
      yes(x, id .. " is in it: " .. line)
      app.press(tonumber(x), tonumber(y))
      app.release(tonumber(x), tonumber(y))
    end
    touch("adopt", "name")
    for _ = 1, 12 do touch("name", "delete") end
    touch("name", "key_m")
    touch("name", "key_o")
    touch("name", "done")
    touch("adopt", "adopt")
    same(app.pet and app.pet.name, "Mo", "the pet's name")
    app.resize(1200, 540)
    touch("home", "settings")
    same(app.screen.name, "settings", "the screen after turning and a tap")
  end)

  test("it says so when a sound can't be heard", function()
    local game = start()
    game.tap("other")
    yes(game.has_said("[sound] tap") and not game.has_said("[no sound]"), "it plays")
    for _, source in ipairs(game.sources) do
      function source.tell() return 0 end
      function source.isPlaying() return false end
    end
    game.tap("coat")
    yes(game.has_said("[no sound] tap"), "without a speaker it says so")
  end)

  test("the arrow keys get everywhere, on every screen", function()
    local game = adopt()
    local app = game.app
    app.pet.poops = 3
    local function all(where)
      local spots = app.screen.spots()
      local reached, way = { [spots[1].id] = true }, { spots[1].id }
      for _, id in ipairs(way) do -- grows while it runs
        for _, key in ipairs({ "up", "down", "left", "right" }) do
          app.touch.focus = id
          app.touch.key(key)
          if not reached[app.touch.focus] then
            reached[app.touch.focus] = true
            way[#way + 1] = app.touch.focus
          end
        end
      end
      for _, spot in ipairs(spots) do yes(reached[spot.id], "the arrow keys reach " .. spot.id .. " " .. where) end
      app.touch.focus = nil
    end
    for _, size in ipairs(SCREENS) do
      local name = "on " .. size[1] .. "x" .. size[2]
      app.resize(size[1], size[2])
      all(name)
      app.card("name", "Bo", function() end)
      all(name .. ", typing")
      app.close_card()
      app.card("settings")
      all(name .. ", settings")
      app.close_card()
    end
  end)

  test("a new name", function()
    local game = adopt()
    game.tap("settings")
    game.tap("rename")
    for _ = 1, 12 do game.tap("delete") end
    game.tap("done")
    same(game.app.screen.name, "name", "the screen, since a pet needs a name")
    yes(not game.spot("space"), "there is no key for a space")
    -- One word, at most three digits: what doesn't fit is left out. The second space is one that doesn't break.
    for _, one in ipairs({ { "  Mr. Bo-2!  ", "MrBo2" }, { "a\194\160b\226\128\131c\t\n", "Abc" }, { "r2d2c3p0", "R2d2c3p" }, { "0123456", "012" },
      { "zoë ŝ×÷\240\159\144\182", "Zoëŝ" }, { "abcdefghijklmnopqrstuvwxyz", "Abcdefghijkl" } }) do
      for _ = 1, 12 do game.app.key("backspace") end
      game.app.text(one[1])
      game.app.key("space")
      game.tap("done")
      same(game.app.pet.name, one[2], "the name after typing '" .. one[1] .. "'")
      game.tap("settings")
      game.tap("rename")
    end
    for _ = 1, 12 do game.app.key("backspace") end
    game.app.text("Bo")
    game.tap("done")
    same(start({ clock = game.clock }).app.pet.name, "Bo", "the name after a restart")
    game.tap("settings")
    game.tap("rename")
    game.tap("another")
    game.tap("done")
    yes(game.app.pet.name ~= "", "a name the game suggested")
    for _, name in ipairs(game.app.names) do yes(name:find("^%u%l+$") and #name <= 12, "the game may suggest " .. name) end
  end)

  -- ---- Sound ----

  test("volumes apart, kept, and nothing plays on and on unasked", function()
    local game = adopt()
    game.pass(HOUR, 600)
    for _, source in ipairs(game.sources) do yes(not source.looping, "nothing loops before somebody asks") end
    game.tap("settings")
    for _ = 1, 6 do game.tap("effects less") end
    same(game.app.settings.effects, 0, "the volume of the sounds")
    local times = 0
    for _, source in ipairs(game.sources) do times = times + source.times end
    game.tap("back")
    game.tap("pet")
    for _, source in ipairs(game.sources) do times = times - source.times end
    same(times, 0, "sounds played at volume 0")

    local radio
    for _, spot in ipairs(game.app.screen.spots()) do radio = radio or spot.id:match("^radio.*") end
    game.app.touch.focus = radio
    game.app.key("return")
    yes(game.app.settings.music > 0, "the radio is on")
    for _ = 1, 5000 do
      game.pass(0)
      if game.has_said("[music]") then break end
    end
    yes(game.has_said("[music]"), "the tune gets ready")
    local tune = game.sources[#game.sources]
    yes(tune.looping and tune.playing and tune.kind == "static", "it plays, whole in memory, again and again")
    game.app.touch.focus = radio
    game.app.key("return")
    yes(not tune.playing, "the radio is off")
    local again = start()
    same(again.app.settings.effects, 0, "the volume of the sounds after a restart")
    same(again.app.settings.music, 0, "the radio after a restart")
  end)

  local function sound_data(count, rate) return love.sound.newSoundData(count, rate, 16, 1) end -- as in love2d/sound.lua

  test("the tune: loud enough, not too loud, and no seam", function()
    local synth = require("love2d.synth")(sound_data, love.math.random)
    local work = synth.tune(require("content.music"), love.timer.getTime)
    local began, data = love.timer.getTime(), nil
    repeat data = work(0.01) until data
    local took = love.timer.getTime() - began
    local peak, step, count = 0, 0, data:getSampleCount()
    for i = 0, count - 1 do
      peak = math.max(peak, math.abs(data:getSample(i)))
      if i > 0 then step = math.max(step, math.abs(data:getSample(i) - data:getSample(i - 1))) end
    end
    yes(peak > 0.2 and peak < 0.95, "its peak is " .. peak)
    local seam = math.abs(data:getSample(0) - data:getSample(count - 1))
    yes(seam <= step, "the seam jumps by " .. seam .. ", and the tune itself by at most " .. step)
    t.note("the tune lasts %.1f s, takes %d KB and %.2f s of work", data:getDuration(), data:getSize() / 1024, took)
  end)

  test("every sound can be made", function()
    local synth = require("love2d.synth")(sound_data, love.math.random)
    local function try(name, recipe)
      local data, peak = synth.sound(recipe), 0
      for i = 0, data:getSampleCount() - 1 do peak = math.max(peak, math.abs(data:getSample(i))) end
      yes(peak > 0.03 and peak < 0.95, "the peak of " .. name .. " is " .. peak)
    end
    for name, recipe in pairs(require("content.sounds")) do try(name, recipe) end
    for _, species in ipairs(require("content.list").species) do try(species, require("content.species." .. species).voice) end
  end)

  -- With a window the pictures try it too: tests/game/pictures/main.lua.
  for _, system in ipairs({ "Windows", "Web", "iOS" }) do
    test("LÖVE's part passes the small test for a platform's own part, on " .. system, function()
      love.graphics, love.audio = t.stand_ins.graphics(), t.stand_ins.audio()
      local real = love.system.getOS
      love.system.getOS = function() return system end
      local made, platform = pcall(require("love2d.platform"), function() end, 0, function() end)
      love.system.getOS = real
      if not made then error(platform) end
      require("tests.platform")(platform, function(paint) paint() end)
      for _ = 1, 40 do platform.update(0.05) end
    end)
  end

  test("the files for other platforms sound the same as what LÖVE makes", function()
    local files, count = require("tests.sounds"), 0
    local synth = require("love2d.synth")
    files.all(require, function(name, file)
      local mine = synth(sound_data, files.chance()) -- the same noise in both
      local species, data = name:match("^voice%-(.+)$"), nil
      if name == "music" then
        data = mine.tune(require("content.music"), function() return 0 end)(1)
      else
        data = mine.sound(species and require("content.species." .. species).voice or require("content.sounds")[name])
      end
      same(data:getSampleCount(), #file.samples, "how many samples " .. name .. " has")
      same(data:getSampleRate(), file.rate, "how many a second " .. name .. " has")
      local off = 0
      for i = 0, #file.samples - 1 do off = math.max(off, math.abs(data:getSample(i) * 32767 - file.samples[i + 1])) end
      yes(off < 8, name .. " is off by " .. off .. " of 32767") -- LÖVE counts with fewer digits
      count = count + 1
    end)
    yes(count > 20, "only " .. count .. " sounds")
  end)

  -- ---- Content ----

  test("a new species is a file and a drawing, and no code", function()
    local on = {
      load = {
        ["content.list"] = { species = { "hamster", "dog" }, languages = { "en" } },
        ["content.species.hamster"] = { order = 0, gait = "steps", voice = { { "sine", 900, 1200, 0.1, 0.3 } } },
        ["art.species.hamster"] = require("art.species.cat"),
      },
    }
    local game = start(on)
    yes(has_text(game.draw(), "hamster"), "it is shown, even without a word of its own")
    game.tap("adopt")
    same(game.app.pet.species, "hamster", "the pet's species")
    game.pass(12 * HOUR)
    for _, what in ipairs({ "feed", "pet" }) do game.tap(what) end
    same(start(on).app.pet.species, "hamster", "the species after a restart")
  end)

  test("every word comes from content/words/, and what a translation lacks is English", function()
    local made_up = { language = ":made up:", letters = { "abc" } }
    local function mark(from)
      local to = {}
      for key, value in pairs(from) do to[key] = type(value) == "string" and ":" .. value or type(value) == "table" and key ~= "letters" and mark(value) or nil end
      return to
    end
    for key, value in pairs(mark(require("content.words.en"))) do made_up[key] = made_up[key] or value end
    made_up.nap = nil
    local names = {}
    for _, name in ipairs(require("content.names")) do names[name:lower()] = true end
    local game = start({ load = {
      ["content.words.zz"] = made_up, ["content.list"] = { species = { "dog", "cat" }, languages = { "en", "zz" } },
    } })
    local app = game.app
    app.card("settings")
    game.tap("language")
    same(app.settings.language, "zz", "the language")
    game.app.close_card()
    local function check(where)
      -- A line that is broken in two has its mark in the first part only, so each screen is read as one.
      for _, one in ipairs(game.draw().texts) do
        local text = one.text:gsub("_$", "") -- where the next letter goes
        local known = text:find(":", 1, true) or text:find("^[%d+<-]*$") or text == "nap" or #text == 1
          or names[text] or app.pet and text:find(app.pet.name:lower(), 1, true)
        if not known then
          local whole = false
          for _, value in pairs(made_up) do
            if type(value) == "string" and value:find(text, 1, true) then whole = true end
            if type(value) == "table" then for _, word in pairs(value) do if word:find(text, 1, true) then whole = true end end end
          end
          yes(whole, "'" .. text .. "' on the screen " .. where .. " comes from the words")
        end
      end
    end
    game.tap("name")
    for _ = 1, 12 do game.tap("delete") end
    app.text("a")
    check("name")
    game.tap("done")
    game.tap("adopt")
    check("home")
    for _ = 1, 4 do game.tap("feed") end
    check("home, declined")
    game.tap("settings")
    check("settings")
  end)

  test("a pet of a species that only a newer game knows: the home opens, and it can be cared for", function()
    local disk = t.stand_ins.disk()
    local game = adopt({ disk = disk })
    game.app.household.pets[game.app.pet.id].species = "unicorn"
    game.tap("feed")
    local old = start({ disk = disk, clock = game.clock + 9 * HOUR })
    yes(old.has_said("[home] fine"), "it opens: " .. tostring(old.has_said("[home]")))
    old.draw()
    for _, what in ipairs({ "pet", "feed", "play", "nap", "wash" }) do
      old.tap(what)
      old.pass(5, 100)
    end
    same(start({ disk = disk, clock = old.clock }).app.pet.species, "unicorn", "the species, for the newer game")
  end)

  test("a species that is still on its way", function()
    local missing = {}
    local game = start({ missing = missing })
    missing["art.species.cat"], missing["art.species.snail"] = true, true
    game = start({ missing = missing })
    yes(game.wants["art.species.cat"] and game.wants["art.species.snail"], "it asks for what is missing")
    game.tap("other")
    game.draw()
    game.tap("coat")
    game.tap("adopt")
    same(game.app.screen.name, "adopt", "nobody can adopt what isn't there")
    missing["art.species.cat"] = nil
    game.pass(1, 5)
    game.draw()
    game.tap("adopt")
    same(game.app.pet.species, "cat", "the species, once it is there")

    -- The pet itself is missing at the next start: the home runs without it until it comes.
    missing["art.species.cat"] = true
    local again = start({ missing = missing, clock = game.clock + 9 * HOUR })
    again.draw()
    again.tap("feed")
    missing["art.species.cat"] = nil
    again.pass(1, 5)
    yes(again.app.actor.drawing, "it is there")
    again.draw()
  end)
end
