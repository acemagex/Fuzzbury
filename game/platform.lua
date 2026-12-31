-- The whole list of what the game may ask of a platform. Each platform has a part of its own that makes such a table
-- and hands it to game/app.lua. The game gets only what stands here: anything else is an error, on every platform.
--
--   load(name)             a file of the game, such as "content.home" or "art.species.dog". Nil while it isn't there yet:
--                          then it is on its way, now that somebody has asked for it
--   soon(name)             the player may want to see it next. Whoever needs time to get a file begins now, all others do
--                          nothing: on a board a species is loaded only when it is shown
--   now()                  whole seconds since 1 January 2026 UTC, never the result of a "/". A clock that nobody has set
--                          shows a time from before the game existed
--   random()               from 0 up to, but not, 1; it starts differently on each device (core/ makes labels with it)
--   say(format, ...)       a line for a log, which the web page and the tests listen to
--
--   can.type               whether a name can be typed there. Without it one can only be chosen
--
--   disk.read(name)        the text in a file; nil when there is none; nil and why when it couldn't be read. The next try
--                          may find it whole, so the game must not take that for "there is none"
--   disk.write(name, text) true, or nil and why not
--   disk.kept()            whether all that was written is safe, whatever happens to the device now
--
--   sound.play(name, pitch)      one of content/sounds.lua, or "voice-dog": the voice of a species. 1 is its usual pitch
--   sound.volume(kind, volume)   of "effects" or "music", from 0 to 1. Music plays as long as it isn't 0
--
--   draw.begin(colour, left, top, scale)   a new picture, all of it in this colour. From here on everything is counted in
--                          art pixels from this corner, each as large as `scale` real ones
--   draw.finish()          the picture is ready to be shown
--   draw.window(x, y, w, h)   nothing outside of it is drawn, until draw.window()
--   draw.frame(drawing, age, number, coat, x, y)   a frame of the packed art, such as "species/dog", "baby", 3, standing at
--                          x,y, in the first, second... of its coats
--   draw.fill(colour, x, y, w, h)
--   draw.text(colour, text, x, y)   one line, from its upper left corner, in the letters of the packed art. It holds no
--                          others: game/letters.lua sees to that. Each is as wide as the pack says, and then comes the gap
--
-- Colours are names of art/palette.txt. All places and sizes are whole numbers.
--
-- What the platform tells the game stands in game/app.lua: a new size, fingers, keys, that time has passed.
--
-- The list grows only when all platforms can do the new thing, or when it comes with a yes or no in `can`.

local LIST = {
  platform = { "load", "soon", "now", "random", "say", "can", "disk", "sound", "draw" },
  can = { "type" },
  disk = { "read", "write", "kept" },
  sound = { "play", "volume" },
  draw = { "begin", "finish", "window", "frame", "fill", "text" },
}

local function only(what, from)
  local mine = {}
  for _, name in ipairs(LIST[what]) do
    if from[name] == nil then error("the platform's part lacks " .. what .. "." .. name, 0) end
    mine[name] = LIST[name] and only(name, from[name]) or from[name]
  end
  return setmetatable(mine, {
    __index = function(_, key) error(what .. "." .. tostring(key) .. " is not on the list in game/platform.lua", 2) end,
  })
end

return function(platform)
  local world = only("platform", platform)
  local now = world.now()
  if now ~= math.floor(now) or math.type and math.type(now) ~= "integer" then
    error("the platform's time is not a whole number: " .. tostring(now), 0)
  end
  return world
end
