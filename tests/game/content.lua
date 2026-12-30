-- content/ is data, and here is what it has to hold: every word, sound, sign and drawing that something asks for, in
-- letters that we have drawn, and short enough for the smallest screens. tests/game/run.lua runs it on every Lua.
--
-- Nothing here names a species, a language or a thing: a new one is checked by itself. What only the tools can see, such
-- as how large a drawing is for a board, stands in tools/check-content.js.

local AGES = { "baby", "adult", "elder" }
local WAVES = { sine = true, triangle = true, square = true, noise = true }
local ONE = "[^\128-\191][\128-\191]*" -- one letter

-- The narrowest view that the layout makes upright, and the narrowest that lies on its side. Every other has more room.
-- Then the pocket boards 1.8, 1.75, 2.06, 2.16 and 1.32 (knowledge/technical/pocket-boards.md, also for what is a guess).
local SCREENS = {
  { w = 320, h = 464 }, { w = 480, h = 320 },
  { w = 368, h = 448, shape = { finger = 115, corner = 64 } }, { w = 466, h = 466, shape = { finger = 94, corner = 233 } },
  { w = 410, h = 502, shape = { finger = 111, corner = 64 } }, { w = 480, h = 480, shape = { finger = 111, corner = 64 } },
  { w = 466, h = 466, shape = { finger = 125, corner = 233 } },
}

return function(with)
  local load, test, start, tap = with.load, with.test, with.start, with.tap
  local list, words = load("content.list"), load("content.words.en")
  local core, art = load("core"), load("game.pack")(load)
  local letters = load("game.letters")(art.index.letters)

  -- Collects all that is wrong, since one new species may lack several things.
  local function checked(name, body)
    test(name, function()
      local wrong = {}
      body(function(fine, what) if not fine then wrong[#wrong + 1] = what end end)
      if #wrong > 0 then error(table.concat(wrong, "\n       "), 0) end
    end)
  end

  -- ---- Drawings, sounds and words for everything ----

  local function voiced(yes, tones, who)
    yes(tones and #tones > 0, who .. " has no sound")
    for i, tone in ipairs(tones or {}) do
      local wave, from, to, seconds, loud, after = tone[1], tone[2], tone[3], tone[4], tone[5], tone[6] or 0
      yes(WAVES[wave] and from > 0 and to > 0 and seconds > 0 and seconds <= 5 and loud > 0 and loud <= 1 and after >= 0 and after <= 5,
        who .. ": its tone " .. i .. " is not { wave, from, to, seconds, loud, after }")
    end
  end

  checked("every species has its drawings, its word, a voice and a way to go", function(yes)
    local listed, order = {}, -1
    for _, name in ipairs(list.species) do
      local about = load("content.species." .. name)
      listed[name] = true
      yes(about.order > order, name .. ": the order " .. about.order .. " belongs to another species as well")
      order = about.order
      yes(about.gait == "steps" or about.gait == "glides", name .. " neither steps nor glides")
      voiced(yes, about.voice, name)
      yes(words.species[name], "content/words/en.lua: species has no word for " .. name)
      yes(art.at("species/" .. name), "art/species/ has no " .. name)
      for _, age in ipairs(art.at("species/" .. name) and AGES or {}) do yes(art.species(name, age), name .. " isn't drawn as " .. age) end
    end
    for _, name in ipairs(art.index.species) do yes(listed[name], "content/species/ has no " .. name .. ", which is drawn") end
  end)

  checked("every movement has its sign, its sound and its hold", function(yes)
    local moments, sounds = load("content.moments"), load("content.sounds")
    for name, tones in pairs(sounds) do voiced(yes, tones, "content/sounds.lua: " .. name) end
    for _, name in ipairs({ "tap", "coin", "poop", "clean" }) do yes(sounds[name], "content/sounds.lua has no " .. name) end -- game/ plays these itself
    for name, moment in pairs(moments) do
      local who = "content/moments.lua: " .. name
      yes(moment.walk or moment.seconds and moment.seconds > 0, who .. " takes no time")
      yes(moment.sound == "voice" or sounds[moment.sound], who .. " has the sound " .. tostring(moment.sound) .. ", which doesn't exist")
      yes(not moment.sign or art.at("signs/" .. moment.sign), who .. " has the sign " .. tostring(moment.sign) .. ", which art/signs/ lacks")
      for step in string.gmatch(moment.path or "", "[^ ]+") do yes(string.find(step, "^%-?%d+,%-?%d+$"), who .. ": its path has " .. step) end
      for _, species in ipairs(moment.hold and art.index.species or {}) do
        for _, age in ipairs(AGES) do
          yes(art.moment(art.species(species, age), moment.hold), who .. " holds " .. moment.hold .. ", which " .. species .. " lacks as " .. age)
        end
      end
    end
    for what in pairs(core.numbers.cares) do yes(moments[what], "content/moments.lua has no " .. what) end
    for _, what in ipairs(core.numbers.idle.moments) do yes(moments[what], "content/moments.lua has no " .. what) end
    for _, what in ipairs({ "hello", "declined", "young" }) do yes(moments[what], "content/moments.lua has no " .. what) end
  end)

  checked("the tune's voices are all equally long", function(yes)
    local music = load("content.music")
    for i, voice in ipairs(music.voices) do
      local count = 0
      for note in string.gmatch(voice.line, "%S+") do
        count = count + 1
        yes(note == "-" or note == "." or string.find(note, "^[A-G][#b]?%d$"), "content/music.lua: voice " .. i .. " has the note " .. note)
      end
      yes(WAVES[voice.wave] and voice.wave ~= "noise", "content/music.lua: voice " .. i .. " has no wave")
      yes(count == music.beats * voice.notes, "content/music.lua: voice " .. i .. " has " .. count .. " notes instead of " .. music.beats * voice.notes)
    end
  end)

  checked("everything in the home can be seen on every screen", function(yes)
    local home = load("content.home")
    local room, there = art.room(home.room), {}
    local middle = room.middle
    for _, thing in ipairs(room.things) do
      there[thing.name] = true
      yes(art.at("things/" .. thing.name), "art/things/ has no " .. thing.name)
    end
    for thing in pairs(home.uses) do yes(there[thing], "content/home.lua uses " .. thing .. ", which isn't in the room") end
    yes(#home.poops == core.numbers.poop.most, "content/home.lua has " .. #home.poops .. " places for droppings instead of " .. core.numbers.poop.most)
    local places = { home.pet, { home.walks[1], home.walks[2] }, { home.walks[3], home.walks[4] } }
    for _, place in ipairs(home.poops) do places[#places + 1] = place end
    for _, place in ipairs(places) do
      yes(place[1] >= middle.x and place[1] <= middle.x + middle.w and place[2] >= middle.y and place[2] <= middle.y + middle.h,
        "content/home.lua: " .. place[1] .. "," .. place[2] .. " lies outside of the part of the room that every screen shows")
    end
  end)

  -- ---- Words and names ----

  local function drawn(yes, text, where)
    yes(letters.fit(text) == string.lower(text), where .. ' has a letter that art/font.txt lacks: "' .. text .. '"')
  end

  checked("a name that the game suggests is one that a player could type", function(yes)
    local known = {}
    for _, name in ipairs(load("content.names")) do
      local _, long = string.gsub(name, ONE, "")
      local _, digits = string.gsub(name, "%d", "")
      yes(not known[name], "content/names.lua has " .. name .. " twice")
      yes(long >= 1 and long <= 12 and digits <= 3 and not string.find(name, "[ %p]"), "content/names.lua: " .. name .. " is no name")
      drawn(yes, name, "content/names.lua")
      known[name] = true
    end
  end)

  -- What gets filled in, such as {name}, in a fixed order.
  local function gaps(text)
    local found = {}
    for gap in string.gmatch(text, "{[^}]*}") do found[#found + 1] = gap end
    table.sort(found)
    return table.concat(found, " ")
  end

  checked("every language has its keys, only letters that are drawn, and no word that nobody asks for", function(yes)
    for mood in pairs({ happy = 1, content = 1, grumpy = 1 }) do yes(words.mood[mood], "content/words/en.lua: mood lacks " .. mood) end
    for _, need in ipairs(core.numbers.needs) do yes(words.mood[need.mood], "content/words/en.lua: mood lacks " .. need.mood) end
    for _, age in ipairs(AGES) do yes(words.age[age], "content/words/en.lua: age lacks " .. age) end
    for _, language in ipairs(list.languages) do
      local where, mine = "content/words/" .. language .. ".lua", load("content.words." .. language)
      yes(type(mine.language) == "string", where .. " doesn't say what the language calls itself")
      yes(type(mine.letters) == "table" and #mine.letters > 0, where .. " has no keys for typing a name")
      for _, row in ipairs(mine.letters or {}) do
        drawn(yes, row, where)
        local _, keys = string.gsub(row, ONE, "")
        yes(keys <= 15, where .. ": a row of " .. keys .. " keys is too many for a finger") -- 10 pixels each, on a card of 160
      end
      local function compare(here, english, path)
        for key, text in pairs(here) do
          if type(text) == "table" and path == "" and key == "letters" then text = nil end -- seen above
          local wanted = english[key]
          if text and type(wanted) ~= type(text) then
            yes(false, where .. ": " .. path .. key .. " is no word that the game knows")
          elseif type(text) == "table" then
            compare(text, wanted, path .. key .. ".")
          elseif text then
            yes(gaps(text) == gaps(wanted), where .. ": " .. path .. key .. " fills in " .. gaps(text) .. " instead of " .. gaps(wanted))
            if not string.find(key, "^web_") then drawn(yes, string.gsub(text, "{[^}]*}", ""), where .. ": " .. path .. key) end
          end
        end
      end
      compare(mine, words, "")
    end
  end)

  -- ---- The longest words on the smallest screens ----

  local function widest(all)
    local best, most = nil, -1
    for _, text in pairs(all) do
      local _, w = letters.fit(text)
      if w > most or w == most and text < best then best, most = text, w end
    end
    return best
  end

  -- The words of a language, with the longest one wherever there is a choice, so that one look is enough.
  local function longest(language)
    local mine, long = load("content.words." .. language), {}
    for key, english in pairs(words) do
      local text = mine[key] or english
      if type(text) == "table" and key ~= "letters" then
        local all = {}
        for which, one in pairs(english) do all[which] = text[which] or one end
        local best = widest(all)
        text = {}
        for which in pairs(english) do text[which] = best end
      end
      long[key] = text
    end
    return long
  end

  test("the longest words fit the smallest screens, in every language", function()
    local w, alphabet = "", {}
    for letter in string.gmatch("abcdefghijklmnopqrstuvwxyz", ".") do alphabet[letter] = letter end
    for _ = 1, 12 do w = w .. widest(alphabet) end -- the widest name that somebody can type
    for _, language in ipairs(list.languages) do
      local long = longest(language)
      for _, size in ipairs(SCREENS) do
        local files, now = {}, language .. " on " .. size.w .. "x" .. size.h
        local draw, see = with.fits(with.draw(), letters)
        local function begin()
          local app = start(files, { draw = draw, can = { type = not size.shape }, load = function(name)
            if string.find(name, "^content%.words%.") then return long end
            return load(name)
          end })
          app.resize(size.w, size.h, nil, size.shape)
          return app
        end
        local app = begin()
        local function look(where, screen)
          local fine, why = pcall(function()
            see(app, size)
            app.draw()
          end)
          if not fine then error(now .. ", " .. where .. ": " .. tostring(why), 0) end
          for _, spot in ipairs(app.screen.spots()) do -- with each button pressed, which moves its text
            app.touch.down = spot.id
            fine, why = pcall(app.draw)
            app.touch.down = nil
            if not fine then error(now .. ", " .. where .. ", " .. spot.id .. " pressed: " .. tostring(why), 0) end
          end
          if screen and app.screen.name ~= screen then error("this is the screen " .. app.screen.name .. " and not " .. screen) end
        end

        tap(app, "name")
        for _ = 1, 12 do tap(app, "delete") end
        app.text(w)
        look("naming", "name")
        tap(app, "done")
        look("adopting", "adopt")
        tap(app, "adopt")
        if size.shape then -- the name was typed elsewhere
          app.rename(w)
          app.card("name", w, app.rename)
          look("naming it anew", "name")
          app.close_card()
          tap(app, "care")
          look("what it needs", "care")
          app.close_card()
        end
        app.pet.poops = core.numbers.poop.most
        for _, hand in pairs(app.household.hands) do hand.earned = 99999 end
        look("the home with its news", "home")
        for key, text in pairs(long) do -- every line that can be a piece of news
          if type(text) == "string" and (string.find(text, "{name}", 1, true) or string.find(key, "^save_")) then
            app.tell(app.words(key, { name = app.pet.name }))
            look("the news " .. key, "home")
          end
        end
        tap(app, "settings")
        look("the settings", "settings")
        app.close_card()
        for key in pairs(long) do
          if string.find(key, "^save_") then
            app.open("notice", app.words(key))
            look("the notice " .. key, "notice")
          end
        end
      end
    end
  end)
end
