-- Makes every sound of content/ with love2d/synth.lua, in any Lua: tools/sounds.js turns them into files, and the game's
-- tests compare them with those that LÖVE makes.

local sounds = {}

-- An empty sound whose samples are whole numbers of 16 bits, as LÖVE keeps them too.
function sounds.new(count, rate)
  local samples = {}
  for i = 1, count do samples[i] = 0 end
  local sound = { samples = samples, rate = rate }
  function sound.getSample(_, at) return samples[at + 1] / 32767 end
  function sound.setSample(_, at, value)
    value = value * 32767
    samples[at + 1] = value < 0 and math.ceil(value) or math.floor(value)
  end
  return sound
end

-- The noise is the same each time, so the same lines always give the same file.
function sounds.chance()
  local x = 1
  return function()
    x = 171 * x % 30269
    return x / 30269
  end
end

-- `load(name)` gives a file of the game. Calls tell(name, sound) for each: "coin" and all others of content/sounds.lua,
-- "voice-dog" for each species, and "music", the tune, whose end goes on at its beginning.
function sounds.all(load, tell)
  local synth, names, effects = load("love2d.synth"), {}, load("content.sounds")
  for name in pairs(effects) do names[#names + 1] = name end
  table.sort(names)
  for _, name in ipairs(names) do tell(name, synth(sounds.new, sounds.chance()).sound(effects[name])) end
  for _, species in ipairs(load("content.list").species) do
    tell("voice-" .. species, synth(sounds.new, sounds.chance()).sound(load("content.species." .. species).voice))
  end
  tell("music", synth(sounds.new, sounds.chance()).tune(load("content.music"), function() return 0 end)(1))
end

return sounds
