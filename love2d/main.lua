-- Where LÖVE starts. It hands the real clock, disk, screen and speakers to game/app.lua and does nothing else.
-- `node tools/game.js run` puts the program together and starts it.
--
-- For trying things out: --later <hours> sets the clock ahead, --size <width>x<height>, --mute,
-- --seconds <n> ends the game after that time, and --picture then leaves picture.png beside the save.
-- --cloud says "[sendable] <deeds>" as soon as they might go to the cloud, as if there were an empty one that takes
-- a second to answer.

local options = {}
local app, paint, sound, parts
local elapsed, drawn_tick = 0, -1
local on_the_web = love.system.getOS() == "Web"
local on_android = love.system.getOS() == "Android"
local on_ios = love.system.getOS() == "iOS"

local function say(format, ...) print(string.format(format, ...)) end

local function read_options(args)
  for i, word in ipairs(args) do
    local name = string.match(word, "^%-%-(%a+)$")
    if name then options[name] = tonumber(args[i + 1]) or args[i + 1] or true end
  end
end

-- The labels of pets and devices come from here. LÖVE starts with the time in whole seconds, the same on
-- every device that starts in this second; so more goes in that differs. The web page hands in `chance`.
local function seed()
  local address = tonumber(string.match(tostring({}), "0x(%x+)") or "", 16) or 0
  local low = (os.time() + (tonumber(options.chance) or 0)) % 2 ^ 32
  local high = (address + math.floor(love.timer.getTime() * 1e6)) % 2 ^ 32
  love.math.setRandomSeed(low, high)
  for _ = 1, 8 do love.math.random() end
end

-- LÖVE tells of a new size, but not of a phone that is turned upside down: then only the camera changes sides.
-- So this also looks once a second.
local fitted
local function fit()
  local w, h = love.graphics.getDimensions()
  local x, y, safe_w, safe_h = love.window.getSafeArea()
  if on_ios then -- there LÖVE 11.5 answers in points, each of them two or three pixels wide
    local points = love.window.getNativeDPIScale()
    x, y, safe_w, safe_h = x * points, y * points, safe_w * points, safe_h * points
  end
  local now = string.format("%dx%d, free %dx%d at %d,%d", w, h, safe_w, safe_h, x, y)
  if now == fitted then return end
  fitted = now
  say("[view] %s", now)
  app.resize(w, h, { x = x, y = y, w = safe_w, h = safe_h })
end

function love.load(args)
  io.stdout:setvbuf("no")
  read_options(args)
  seed()
  if options.size then
    local w, h = string.match(options.size, "^(%d+)x(%d+)$")
    love.window.updateMode(tonumber(w), tonumber(h))
  elseif not on_the_web and not on_ios then
    -- On a small screen, such as a Raspberry Pi's of 800x480, the window would reach over the edge.
    local w, h, about = love.window.getMode()
    local screen_w, screen_h = love.window.getDesktopDimensions(about.display)
    if w > screen_w or h > screen_h then love.window.maximize() end
  end
  if options.mute then love.audio.setVolume(0) end

  local function load(module)
    local path = string.gsub(module, "%.", "/")
    if love.filesystem.getInfo(path .. ".lua") or love.filesystem.getInfo(path .. "/init.lua") then return require(module) end
  end
  local function read_table(path)
    if love.filesystem.getInfo(path) then return love.filesystem.load(path)() end
  end
  local disk = {
    read = function(name) return love.filesystem.getInfo(name, "file") and love.filesystem.read(name) or nil end,
    write = love.filesystem.write,
  }

  if on_ios then
    -- An iPhone's backup takes along whatever isn't marked. These two stay on this device (game/saving.lua), so they
    -- lie in a folder that the app has marked before the game starts (tools/iphone/main.m).
    local stays = { ["hand.txt"] = "device/hand.txt", ["cloud.txt"] = "device/cloud.txt" }
    local read, write = disk.read, disk.write
    function disk.read(name) return read(stays[name] or name) end
    function disk.write(name, text)
      -- The app couldn't make the folder if the phone was full, and without it nothing at all would be saved. One made
      -- here has no mark until the next start, when the app sets it.
      if stays[name] then love.filesystem.createDirectory("device") end
      return write(stays[name] or name, text)
    end
  end

  if on_the_web then
    -- What is written lies only in memory until the page has put it into the browser's storage. So the page hears
    -- of each write, and leaves in /kept how many of them are safe.
    local wrote = 0
    function disk.write(name, text)
      local fine, why = love.filesystem.write(name, text)
      wrote = wrote + 1
      say("[wrote] %d", wrote)
      return fine, why
    end
    function disk.kept()
      local file = io.open("/kept", "rb")
      if not file then return wrote == 0 end
      local kept = tonumber(file:read("*a"))
      file:close()
      return kept == wrote
    end
  end

  parts = load("love2d.parts")(say, function() if app then app.fresh = true end end)
  local art = load("game.pack")(read_table, parts.want)
  sound = load("love2d.sound")(load("love2d.synth"), load("content.sounds"), load("content.music"), love.timer.getTime, say)
  paint = load("love2d.paint")(art, load("content.signs"))

  local ahead = (tonumber(options.later) or 0) * 3600
  local epoch = load("core").numbers.epoch
  app = load("game.app")({
    load = load,
    list = love.filesystem.getDirectoryItems,
    disk = disk,
    now = function() return os.time() - epoch + ahead end,
    random = love.math.random,
    sound = sound,
    art = art,
    say = say,
  })
  fit()
end

local sendable
local function say_sendable()
  local core, now = app.core, app.world.now()
  if sendable == nil then app.saving.arrived(app.household, nil, 0, now) end
  local text = app.saving.sendable(now) or false
  if text and text ~= sendable then say("[sendable] %.0f", core.household.changes(core.save.read(text))) end
  sendable = text or sendable or false
end

function love.update(dt)
  if math.floor(elapsed + dt) > math.floor(elapsed) then fit() end
  elapsed = elapsed + dt
  parts.update(dt)
  app.update(math.min(dt, 0.25))
  sound.update()
  if options.cloud and app.household and elapsed > 1 then say_sendable() end
  if options.seconds and elapsed > options.seconds then love.event.quit() end
end

function love.draw()
  app.draw(paint)
  if not options.shown then
    options.shown = true
    say("[ready] %dx%d, %s", love.graphics.getWidth(), love.graphics.getHeight(), (love.graphics.getRendererInfo()))
  end
end

function love.mousepressed(x, y, button) if button == 1 then app.press(x, y) end end
function love.mousemoved(x, y) app.move(x, y) end
function love.mousereleased(x, y, button) if button == 1 then app.release(x, y) end end
function love.textinput(text) app.text(text) end
function love.keypressed(key, _, again)
  if key == "f11" then love.window.setFullscreen(not love.window.getFullscreen())
  elseif not again or key == "backspace" then
    -- Android's back button comes as "escape". With nothing left to close it leaves the game, as in other apps.
    if not app.key(key) and key == "escape" and on_android then love.window.minimize() end
  end
end
function love.resize() fit() end
function love.focus(here) if here then app.back_in_front() end end
function love.visible(here)
  say(here and "[here]" or "[away]")
  if here then sound.wake() else sound.rest() end
  app.fresh = true
end

-- LÖVE's own loop draws as often as the screen can show it. A pet sits still most of the time, and a phone's
-- battery is worth more: a new picture comes only when something moves, or ten times a second.
function love.run()
  love.load(love.arg.parseGameArguments(arg), arg)
  love.timer.step()
  local here = true
  return function()
    love.event.pump()
    for name, a, b, c, d, e, f in love.event.poll() do
      if name == "quit" then return a or 0 end
      love.handlers[name](a, b, c, d, e, f)
    end
    -- LÖVE 11.5 doesn't tell when an iPhone's player leaves or comes back. It only stops drawing meanwhile.
    if on_ios and love.graphics.isActive() ~= here then
      here = not here
      love.visible(here)
    end
    local dt = love.timer.step()
    love.update(dt)
    local tick = math.floor(elapsed * 10)
    if love.graphics.isActive() and (app.lively() or tick ~= drawn_tick) then
      drawn_tick = tick
      love.graphics.origin()
      love.draw()
      if options.picture and options.seconds and elapsed > options.seconds - 0.5 then
        options.picture = nil
        love.graphics.captureScreenshot("picture.png")
      end
      love.graphics.present()
    elseif not on_the_web then
      love.timer.sleep(0.005)
    end
  end
end
