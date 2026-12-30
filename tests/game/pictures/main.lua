-- Plays the day of tests/game/day.lua in LÖVE with the game's real drawing, and prints a picture at the end of each
-- scene, as a PNG in base64. Started by tests/game/pictures.js, on Windows and as a web page.

local cage = require("tests.cage")

local function there(path) return love.filesystem.getInfo(path) ~= nil end
local function load(module)
  local path = string.gsub(module, "%.", "/")
  if there(path .. ".lua") or there(path .. "/init.lua") then return require(module) end
end

local scene -- the one that waits for its picture
local function tell(data)
  local png = data:encode("png"):getString()
  print("[picture] " .. string.gsub(scene.name, " ", "_") .. " " .. love.data.encode("string", "base64", png))
  scene = nil
end

-- LÖVE's canvas has too few colours in a browser. There the page is larger than every screen of the day, and the
-- picture is cut out of it. A window on Windows can't be larger than the desktop, so there it is a canvas.
local on_screen = love._os == "Web"
local canvases = {}
local function photo()
  if on_screen then
    scene.draw()
    love.graphics.captureScreenshot(function(shot)
      local data = love.image.newImageData(scene.w, scene.h)
      data:paste(shot, 0, 0, 0, 0, scene.w, scene.h)
      tell(data)
    end)
    scene.taken = true
  else
    local size = scene.w .. "x" .. scene.h
    canvases[size] = canvases[size] or love.graphics.newCanvas(scene.w, scene.h, { dpiscale = 1, format = "rgba8" })
    love.graphics.setCanvas(canvases[size])
    scene.draw()
    love.graphics.setCanvas()
    tell(canvases[size]:newImageData())
  end
end

local function stop(why)
  if why then print("[stopped] " .. why) end
  print("[end]")
  love.event.quit(why and 1 or 0)
  love.update, love.draw = nil, nil
end

function love.errorhandler(why) -- LÖVE's own shows a blue screen and waits
  print("[stopped] " .. tostring(why))
  print("[end]")
  return function() return 1 end
end

local day
function love.load()
  io.stdout:setvbuf("no")
  day = coroutine.create(function()
    require("tests.day")({
      load = load, list = love.filesystem.getDirectoryItems, chance = cage.chance,
      read_table = function(path) return there(path) and love.filesystem.load(path)() or nil end,
      paint = function(art) return load("love2d.paint")(art, load("content.signs")) end,
      draw = function() end, tell = function() end,
      scene = function(screen, name, app, paint, w, h)
        scene = { name = screen .. ", " .. name, w = w, h = h, draw = function() app.draw(paint) end }
        coroutine.yield()
      end,
    })
  end)
end

function love.update()
  if scene then return end
  local fine, why = coroutine.resume(day)
  if not fine then stop(debug.traceback(day, tostring(why))) elseif coroutine.status(day) == "dead" then stop() end
end

function love.draw()
  if not scene or scene.taken then return end
  local w, h = love.graphics.getDimensions()
  if not on_screen or w >= scene.w and h >= scene.h then return photo() end
  -- At its start the page still grows.
  if love.timer.getTime() > 20 then stop(scene.name .. " doesn't fit on a page of " .. w .. "x" .. h) end
end
