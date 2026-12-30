-- Engine test: one pet in one room. Tap it, and it hops and chirps, and the pats are counted.
-- The count is still there after a restart. Drawing and sound are placeholders, made right here.
--
--   love tests/engine [--seconds <n>] [--picture] [--mute]
--
-- --seconds quits after that time, --picture then leaves picture.png beside the save.
-- What a test wants to know is printed, a line each: [ready] [pat] [sound] [save] [frames].

local SHORT_SIDE = 80 -- art pixels along the shorter side of the screen
local HOP_TIME = 0.5
local REACH = 20 -- a tap this near to the pet's middle counts, in art pixels

local COLOURS = {
  k = { 0.29, 0.22, 0.33 }, p = { 0.98, 0.80, 0.69 }, w = { 1, 1, 1 }, r = { 0.96, 0.60, 0.64 },
  wall = { 0.78, 0.87, 0.93 }, floor = { 0.90, 0.80, 0.70 }, board = { 0.97, 0.95, 0.90 },
  sky = { 0.62, 0.82, 0.96 }, rug = { 0.75, 0.68, 0.88 },
}
local PET = {
  "..kk........kk..",
  ".kppk......kppk.",
  ".kpppkkkkkkpppk.",
  ".kppppppppppppk.",
  "kppppppppppppppk",
  "kpppwkppppwkpppk",
  "kpppkkppppkkpppk",
  "kprrpppkkppprrpk",
  "kpppppkppkpppppk",
  "kppppppkkppppppk",
  ".kppppppppppppk.",
  ".kppkppppppkppk.",
  "..kkkkkkkkkkkk..",
}
local EYES_SHUT = { [6] = "kppppppppppppppk" }
local HEART = { ".r.r.", "rrrrr", ".rrr.", "..r.." }

local options = {}
local pats = 0
local awake, asleep, heart, chirp, font, fontSize
local clock, hop, nextBlink, soundAsked = 0, nil, 2, false
local frames, reported = {}, 0

local function say(...)
  print(string.format(...))
end

local function drawing(rows, instead)
  local data = love.image.newImageData(#rows[1], #rows)
  for y, row in ipairs(rows) do
    row = instead and instead[y] or row
    for x = 1, #row do
      local c = COLOURS[row:sub(x, x)]
      if c then data:setPixel(x - 1, y - 1, c[1], c[2], c[3], 1) end
    end
  end
  local image = love.graphics.newImage(data)
  image:setFilter("nearest", "nearest")
  return image
end

-- A short chirp that slides up and fades out.
local function chirpSound()
  local rate, length = 44100, 0.18
  local data = love.sound.newSoundData(math.floor(rate * length), rate, 16, 1)
  local turn = 0
  for i = 0, data:getSampleCount() - 1 do
    local along = i / data:getSampleCount()
    turn = (turn + (600 + 500 * along) / rate) % 1
    data:setSample(i, (math.abs(turn * 4 - 2) - 1) * (1 - along) * 0.4)
  end
  return love.audio.newSource(data, "static")
end

local function layout()
  local w, h = love.graphics.getDimensions()
  local scale = math.max(1, math.floor(math.min(w, h) / SHORT_SIDE))
  local wide, high = math.ceil(w / scale), math.ceil(h / scale)
  local ground = math.floor(high * 0.72) -- where the pet's feet are
  return scale, wide, high, ground
end

local function reportFrames()
  if #frames < 10 then return end
  local sum, slow = 0, 0
  table.sort(frames)
  local middle = frames[math.ceil(#frames / 2)]
  for _, t in ipairs(frames) do
    sum = sum + t
    if t > middle * 1.5 then slow = slow + 1 end
  end
  say("[frames] %d in %.1f s, %.1f a second; ms: middle %.1f, 99%% under %.1f, worst %.1f; late %d",
    #frames, sum, #frames / sum, middle * 1000, frames[math.ceil(#frames * 0.99)] * 1000, frames[#frames] * 1000, slow)
  frames = {}
end

function love.load(args)
  io.stdout:setvbuf("no")
  for i, a in ipairs(args) do
    if a == "--seconds" then options.seconds = tonumber(args[i + 1]) end
    if a == "--picture" then options.picture = true end
    if a == "--mute" then love.audio.setVolume(0) end
  end
  awake, asleep, heart = drawing(PET), drawing(PET, EYES_SHUT), drawing(HEART)
  chirp = chirpSound()
  if love.filesystem.getInfo("save.txt") then
    pats = tonumber((love.filesystem.read("save.txt"))) or 0
  end
end

function love.update(dt)
  clock = clock + dt
  if clock > 2 then frames[#frames + 1] = dt end -- the first moments belong to the start
  if clock - reported > 10 then
    reported = clock
    reportFrames()
  end
  if hop and clock - hop > HOP_TIME then hop = nil end
  if clock > nextBlink + 0.15 then nextBlink = clock + 2 + love.math.random() * 5 end
  if soundAsked and chirp:tell() > 0 then
    soundAsked = false
    say("[sound] it plays")
  end
  if options.seconds and clock > options.seconds then
    options.seconds = nil
    reportFrames()
    if options.picture then love.graphics.captureScreenshot("picture.png") end
    options.leaving = true
  elseif options.leaving then
    love.event.quit()
  end
end

-- LÖVE turns a finger's touch into this too, so it is enough for both.
function love.mousepressed(x, y, button, istouch)
  local scale, wide, _, ground = layout()
  local far = math.sqrt((x / scale - wide / 2) ^ 2 + (y / scale - (ground - #PET / 2)) ^ 2)
  if button ~= 1 or far > REACH then return end
  hop = clock
  pats = pats + 1
  chirp:stop()
  chirp:play()
  soundAsked = true
  say("[pat] %d by %s", pats, istouch and "touch" or "mouse")
  local ok, problem = love.filesystem.write("save.txt", tostring(pats))
  say(ok and "[save] %d" or "[save failed] %d %s", pats, tostring(problem))
end

function love.resize(w, h)
  say("[size] %dx%d", w, h)
end

local function fill(colour, x, y, w, h)
  love.graphics.setColor(COLOURS[colour])
  love.graphics.rectangle("fill", x, y, w, h)
end

function love.draw()
  local scale, wide, high, ground = layout()
  local middle = math.floor(wide / 2)
  love.graphics.push()
  love.graphics.scale(scale) -- a whole number, so every art pixel stays a clean square

  local edge = ground - 10
  fill("wall", 0, 0, wide, edge)
  fill("floor", 0, edge, wide, high - edge)
  fill("board", 0, edge - 3, wide, 3)
  fill("board", middle - 14, edge - 38, 28, 22)
  fill("sky", middle - 12, edge - 36, 11, 18)
  fill("sky", middle + 1, edge - 36, 11, 18)
  for row = -4, 4 do
    local half = math.floor(24 * math.sqrt(1 - (row / 5) ^ 2))
    fill("rug", middle - half, ground + row, half * 2, 1)
  end

  local up = hop and math.floor(12 * math.sin((clock - hop) / HOP_TIME * math.pi)) or 0
  local breath = not hop and math.floor(clock / 0.7) % 2 or 0
  love.graphics.setColor(1, 1, 1)
  love.graphics.draw(clock > nextBlink and asleep or awake, middle - 8, ground - #PET - up + breath)
  if hop then love.graphics.draw(heart, middle + 9, ground - #PET - up - 4) end
  love.graphics.pop()

  local w, h = love.graphics.getDimensions()
  local size = math.max(12, math.floor(math.min(w, h) / 24))
  if size ~= fontSize then
    font, fontSize = love.graphics.newFont(size), size
  end
  love.graphics.setFont(font)
  love.graphics.setColor(COLOURS.k)
  love.graphics.print(string.format("%d pats   %d fps   %dx%d", pats, love.timer.getFPS(), w, h), size, size)

  if not options.ready then
    options.ready = true
    say("[ready] %d pats kept, %dx%d", pats, w, h)
  end
end
