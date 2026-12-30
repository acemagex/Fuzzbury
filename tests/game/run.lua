-- Runs game/ and content/ in whatever Lua loads this file, in the cage of tests/core/cage.lua: a few tests, and then
-- the day of day.lua, whose pictures, sounds and saves become one line for each scene. All Luas have to tell the same.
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
local function start(files, other)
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
      begin = nothing, finish = nothing, window = nothing, frame = nothing, fill = nothing, text = nothing, sign = nothing,
      width = function(text) return 5 * #text end,
    },
  }
  for name, one in pairs(other or {}) do platform[name] = one end
  return load_module("game.app")(platform)
end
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

local digits = load_module("core.plain").digits
local note = part("tests/game/note.lua")
local fine, why = pcall(function()
  part("tests/game/day.lua")({
    load = load_module, chance = cage.chance, tell = tell,
    draw = function(load_here) return note(load_here, digits, tell) end,
    picture = function(app)
      pictures = pictures + 1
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
