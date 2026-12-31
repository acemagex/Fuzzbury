-- LÖVE's part: makes the list in game/platform.lua out of what LÖVE has, on a computer, a phone and the web page.
--
-- `say` writes a line for the log, the clock runs `ahead` by so many seconds, and `arrived()` is called when a file has
-- come that the game asked for. Three functions more than the list are for main.lua: update(dt), rest() and wake().

return function(say, ahead, arrived)
  local on_the_web, on_ios = love.system.getOS() == "Web", love.system.getOS() == "iOS"
  local parts = require("love2d.parts")(say, arrived)

  local function there(name)
    local path = string.gsub(name, "%.", "/")
    return love.filesystem.getInfo(path .. ".lua") or love.filesystem.getInfo(path .. "/init.lua")
  end
  local function soon(name)
    local species = string.match(name, "^art%.species%.(.+)$") -- nothing else comes later
    if species and not there(name) then parts.want("species/" .. species) end
  end
  local function load(name)
    if there(name) then return require(name) end
    soon(name)
  end

  local disk = {
    read = function(name)
      if not love.filesystem.getInfo(name, "file") then return nil end
      local text, why = love.filesystem.read(name)
      if text then return text end -- LÖVE gives its size too
      return nil, tostring(why)
    end,
    write = love.filesystem.write,
    kept = function() return true end,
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

  local epoch = load("core").numbers.epoch
  local sound = load("love2d.sound")(load, love.timer.getTime, say)
  return {
    load = load,
    soon = soon,
    now = function() return os.time() - epoch + math.floor(ahead) end,
    random = love.math.random,
    say = say,
    can = { type = true },
    disk = disk,
    sound = sound,
    draw = load("love2d.draw")(load),

    update = function(dt)
      parts.update(dt)
      sound.update()
    end,
    rest = sound.rest,
    wake = sound.wake,
  }
end
