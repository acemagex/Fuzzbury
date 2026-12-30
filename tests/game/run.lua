-- Runs game/ and content/ in whatever Lua loads this file, in the cage of tests/core/cage.lua: a few tests, those of
-- content.lua, and then the day of day.lua, whose pictures, sounds and saves become one line for each scene. All Luas have to tell the same.
-- Start it with: node tools/test-luas.js
--
-- FUZZBURY_FILES holds the files as texts. With FUZZBURY_SCENE, such as "phone, adopted", it also tells everything that
-- goes into that line. Gives the number of tests that failed.

local cage = assert((loadstring or load)(FUZZBURY_FILES["tests/core/cage.lua"], "@tests/core/cage.lua"))()
local loaded = {}

-- `load` in game/platform.lua: the file, or nil when there is none.
local function load_module(module)
  if loaded[module] == nil then
    local path = string.gsub(module, "%.", "/")
    local name = FUZZBURY_FILES[path .. ".lua"] and path .. ".lua" or path .. "/init.lua"
    if not FUZZBURY_FILES[name] then return nil end
    local folder = string.match(name, "^(%a+)/")
    local allowed = folder == "core" and cage.rules or folder == "game" and cage.game or cage.data
    loaded[module] = cage.load(FUZZBURY_FILES[name], name, allowed, folder .. "/", folder == "core" and load_module or nil)()
  end
  return loaded[module]
end

local function part(name)
  return assert((loadstring or load)(FUZZBURY_FILES[name], "@" .. name))()
end

-- ---- Tests ----

local tests = {}
local function test(name, body) tests[#tests + 1] = { name = name, body = body } end
local function same(is, wanted, what)
  if is ~= wanted then error(what .. ": " .. tostring(is) .. " instead of " .. tostring(wanted), 2) end
end

-- A game without a picture and a sound, for tests that need no more. `other` changes what the platform gives.
local nothing = function() end
local function platform_for(files, other)
  local platform = {
    load = load_module, soon = nothing, random = cage.chance(1), now = function() return 40000001 end, say = nothing,
    can = { type = true },
    disk = {
      read = function(name) return files[name] end,
      write = function(name, text)
        files[name] = text
        return true
      end,
      kept = function() return true end,
    },
    sound = { play = nothing, volume = nothing },
    draw = {
      begin = nothing, finish = nothing, window = nothing, frame = nothing, fill = nothing, text = nothing,
    },
  }
  for name, one in pairs(other or {}) do platform[name] = one end
  return platform
end
local function start(files, other) return load_module("game.app")(platform_for(files, other)) end
-- Touches what has this id on the screen, or gives false.
local function tap(app, id)
  for _, spot in ipairs(app.screen.spots()) do
    if spot.id == id then
      spot.act()
      return true
    end
  end
  return false
end

test("game/ can reach no clock, no chance, no file and no platform, and content/ nothing at all", function()
  for _, reach in ipairs({ "os.time()", "math.random()", "math.sin(1)", "io.open('x')", "print('x')", "love.graphics", "require('x')" }) do
    if pcall(cage.load("return " .. reach, "a try", cage.game, "game/")) then error(reach .. " was possible") end
  end
  if pcall(cage.load("return math.floor(1)", "a try", cage.data, "content/")) then error("content/ could use something") end
  same(cage.load("return math.sqrt(4)", "a try", cage.game, "game/")(), 2, "what is allowed")
end)

-- With 32 bits a clock that only counts on stands still after 24 days, at ten pictures a second.
test("a platform gives the whole list, and the game gets nothing else", function()
  local app = start({})
  local fine, why = pcall(function() return app.world.clipboard end)
  same(fine, false, "whether the game may ask for something that isn't on the list")
  if not string.find(tostring(why), "clipboard is not on the list", 1, true) then error("it says instead: " .. tostring(why)) end
  same(pcall(function() return app.world.can.fly end), false, "nor whether it can do something that isn't on it")
  same(pcall(start, {}, { disk = { read = nothing, write = nothing } }), false, "whether a part without disk.kept will do")
  for _, now in ipairs({ 40000001.5, math.type and 40000001 / 1 or 0.5 }) do
    same(pcall(start, {}, { now = function() return now end }), false, "whether a broken time will do")
  end
end)

test("the small test for a platform's own part runs here too, with stand-ins", function()
  local try, draw = part("tests/game/platform.lua"), part("tests/game/note.lua")(load_module, load_module("core.plain").digits, nothing)
  local function show(paint) paint() end
  try(platform_for({}, { draw = draw }), show)
  same(pcall(try, platform_for({ ["home-a.txt"] = "copy 1 1 1\n" }, { draw = draw }), show), false, "whether it touches a player's save")
  same(pcall(try, platform_for({}, { draw = draw, random = function() return 1 end }), show), false, "whether a chance of 1 will do")
end)

test("where nobody can type, a name can still be chosen", function()
  local app = start({}, { can = { type = false } })
  app.resize(368, 448)
  local typed
  app.card("name", "Bo", function(name) typed = name end)
  app.text("x")
  app.key("backspace")
  same(tap(app, "key q") or tap(app, "delete"), false, "whether there are keys")
  app.draw()
  tap(app, "done")
  same(typed, "Bo", "the name, if nothing else is chosen")
  app.card("name", "Bo", function(name) typed = name end)
  tap(app, "another")
  tap(app, "done")
  if typed == "Bo" then error("no other name was chosen") end
end)

test("a pet still breathes after weeks", function()
  local actor = load_module("game.actor")(load_module("content.moments"), load_module("content.home"), function() return 0 end)
  local drawing = load_module("game.pack")(load_module).species("dog", "baby")
  actor.wear(drawing)
  for i = 1, 40000 do
    actor.update(0.25)
    local off = (actor.pose().tick - math.floor(i * 2.5)) % drawing.breath.length
    if off > 1 and off < drawing.breath.length - 1 then error("the breath is out of step after " .. i / 4 .. " s") end
  end
  if actor.clock > 4096 then error("the clock stands at " .. actor.clock .. " s and only counts on") end
end)

test("a chance that a device rounds up to 1 breaks nothing", function()
  local app = start({}, { random = function() return 1 end })
  app.resize(960, 640)
  local typed
  app.card("name", "", function(name) typed = name end)
  tap(app, "another")
  tap(app, "done")
  same(typed, app.names[#app.names], "the last name of the list, suggested on the card")
  tap(app, "adopt")
  same(app.pet.name, app.names[#app.names], "and suggested at the start")
  if not app.core.numbers.personalities[app.pet.personality] then error("a personality that doesn't exist") end
end)

test("whole numbers are written without a point", function()
  local files = {}
  local app = start(files)
  app.set("music", 4 / 2)
  same(string.match(files["settings.txt"], "music [^\n]*"), "music 2", "the volume in the file")
  same(start(files).settings.music, 2, "the volume after a new start")
end)

test("what of a text our letters can show", function()
  local about = { letters = " abelmnostz\226\150\161", wide = { 3, 4, 4, 4, 2, 5, 4, 4, 4, 3, 4, 4 }, gap = 1 }
  local letters = load_module("game.letters")(about)
  local function shown(text, wanted, wide)
    for _ = 1, 2 do -- the second time from its memory
      local is, w = letters.fit(text)
      same(is, wanted, "what is shown of " .. text)
      same(w, wide or w, "how wide that is")
    end
  end
  shown("Zoe Bella", "zoe bella", 5 + 5 + 5 + 4 + 5 + 5 + 3 + 3 + 5)
  shown("Zo\195\171", "zoe", 15) -- with two dots
  shown("\197\129\195\147\197\153\197\189", "lo\226\150\161z") -- a stroke, accents, a plain letter that isn't drawn
  shown("me\204\129o", "meo") -- an accent by itself
  shown("a\195\159\208\150\240\159\144\182b", "a\226\150\161\226\150\161\226\150\161b", 25)
  shown("\129a\255\nb\195", "\226\150\161a\226\150\161\226\150\161b\226\150\161") -- broken text
  shown("", "", 0)
  for i = 1, 200 do letters.fit("z" .. i) end -- more than it remembers
  shown("Bella", "bella", 5 + 5 + 3 + 3 + 5)
  about.letters, about.wide[13] = about.letters .. "\195\171", 4
  letters = load_module("game.letters")(about)
  shown("Zo\195\171 ZO\195\139 \195\169", "zo\195\171 zo\195\171 e") -- once it is drawn, its capital shows it too
end)

test("the save keeps a name as it was typed, also with letters that aren't drawn", function()
  local files, drawn = {}, {}
  local function draw() return { draw = part("tests/game/note.lua")(load_module, load_module("core.plain").digits, function(line) drawn[#drawn + 1] = line end) } end
  local app = start(files, draw())
  app.resize(960, 640)
  tap(app, "name")
  for _ = 1, 12 do tap(app, "delete") end
  local typed = "Zo\195\171\195\159\195\134\197\129\197\159\200\152" -- e with dots, sharp s, AE, L with a stroke, s and S with a hook
  for letter in string.gmatch(typed, ".[\128-\191]*") do app.text(letter) end
  app.draw()
  tap(app, "done")
  app.draw()
  tap(app, "adopt")
  app.draw()
  same(app.pet.name, typed, "the name in the game")
  local box, shows = "\226\150\161", 0
  for _, line in ipairs(drawn) do
    if string.find(line, "zoe" .. box .. box .. "lss", 1, true) then shows = shows + 1 end
  end
  if shows < 3 then error("the name is shown as something else than zoe, two boxes, lss") end
  local bytes = string.gsub(typed, "[\128-\255]", function(byte) return string.format("%%%02X", string.byte(byte)) end)
  if not string.find(files["home-a.txt"], " name " .. bytes .. "\n", 1, true) then error("the save has another name:\n" .. files["home-a.txt"]) end

  app = start(files, draw())
  app.resize(960, 640)
  same(app.pet.name, typed, "the name after a new start")
  tap(app, "settings")
  tap(app, "rename")
  app.draw()
  tap(app, "done")
  same(app.pet.name, typed, "the name after a look at its card")
  app.care("stroke")
  same(start(files).pet.name, typed, "the name after one more save")

  -- A newer game may allow more. Such a name is neither changed nor cut.
  typed = "\208\150\209\131\208\186 9876 of the long name"
  app.pet.name = typed
  app.care("stroke")
  app = start(files, draw())
  app.resize(960, 640)
  app.draw()
  app.card("name", app.pet.name, app.rename)
  app.draw()
  same(app.pet.name, typed, "a name that this game would not let anybody type")
end)

test("a save can be read again, whatever the clock shows", function()
  local files = {}
  local app = start(files)
  app.resize(960, 640)
  app.adopt("dog", "honey", "Bo")
  same(string.match(files["home-a.txt"], "^copy (%d+ %d+)"), "1 40000001", "number and time of the copy")
  local saving = load_module("game.saving")(app.core, app.world.disk, cage.chance(2))
  local _, state = saving.open(40000002)
  same(state, "fine", "the home when it is opened again")
end)

part("tests/game/content.lua")({
  load = load_module, test = test, start = start, tap = tap, fits = part("tests/game/fits.lua"),
  draw = function() return part("tests/game/note.lua")(load_module, load_module("core.plain").digits, nothing) end,
})

local failed = 0
for _, one in ipairs(tests) do
  local fine, why = pcall(one.body)
  if not fine then
    failed = failed + 1
    print("  RED: " .. one.name .. "\n       " .. tostring(why))
  end
end

-- ---- The day ----

local lines, pictures, things, sum = {}, 0, 0, 0
local everything = {} -- what goes into the next line, for FUZZBURY_SCENE
local function tell(text)
  things = things + 1
  if FUZZBURY_SCENE then everything[things] = text end
  for i = 1, #text do sum = (sum * 31 + string.byte(text, i)) % 65521 end
  sum = (sum * 31 + 10) % 65521
end

-- The English words, but one that isn't there is an error. The game itself shows the name of the word instead.
local function strict(words, path)
  local copy = {}
  for key, word in pairs(words) do copy[key] = type(word) == "table" and key ~= "letters" and strict(word, path .. key .. ".") or word end
  return setmetatable(copy, { __index = function(_, key) error("content/words/en.lua has no " .. path .. tostring(key), 0) end })
end
local english = strict(load_module("content.words.en"), "")

local digits = load_module("core.plain").digits
local note, fits, see = part("tests/game/note.lua"), part("tests/game/fits.lua"), nil
local fine, why = pcall(function()
  part("tests/game/day.lua")({
    load = function(name)
      if name == "content.words.en" then return english end
      return load_module(name)
    end,
    chance = cage.chance, tell = tell,
    draw = function(load_here)
      local draw
      draw, see = fits(note(load_here, digits, tell), load_module("game.letters")(load_module("art.pack").letters))
      return draw
    end,
    picture = function(app, screen)
      pictures = pictures + 1
      see(app, screen)
      app.draw()
    end,
    scene = function(screen, name)
      local title = screen .. ", " .. name
      lines[#lines + 1] = string.format("%s: %s pictures, %s things, %s", title, digits(pictures), digits(things), digits(sum))
      if title == FUZZBURY_SCENE then
        for _, one in ipairs(everything) do print("detail: " .. string.gsub(one, "\n", "\ndetail:   ")) end
      end
      pictures, things, sum, everything = 0, 0, 0, {}
    end,
  })
end)
if not fine then
  failed = failed + 1
  print("  RED: the day stopped after " .. (lines[#lines] or "nothing") .. "\n       " .. tostring(why))
end

-- tools/test-luas.js reads this line, and the day.
print(string.format("%d passed, %d failed on %s", #tests + 1 - failed, failed, cage.lua))
for _, line in ipairs(lines) do print("story: " .. line) end
return failed
