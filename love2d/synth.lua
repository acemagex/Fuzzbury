-- Makes the stand-in sounds and the tune out of the lines in content/. Real recordings can take their place
-- in sound.lua without the rest of the game noticing.
--
-- It uses nothing of LÖVE, since tools/sounds.js makes files with it for the platforms that can't do this at their start.
-- `new(count, rate)` gives an empty sound with LÖVE's getSample and setSample, and `random()` is for the noise.

local RATE = 22050 -- samples a second for the sounds
local TUNE_RATE = 16000 -- the tune is long; this keeps it under a megabyte
local STEPS = 256

local waves = { sine = {}, triangle = {}, square = {} }
for i = 0, STEPS do -- one more than needed, against rounding
  local turn = i / STEPS
  waves.sine[i] = math.sin(turn * 2 * math.pi)
  waves.triangle[i] = 1 - math.abs(turn * 4 - 2)
  waves.square[i] = turn < 0.5 and 0.6 or -0.6
end

local HALF_TONES = { C = 0, D = 2, E = 4, F = 5, G = 7, A = 9, B = 11 }
local function pitch(note)
  local letter, mark, octave = string.match(note, "^([A-G])([#b]?)(%d)$")
  if not letter then error("content/music.lua: not a note: " .. note) end
  local half = HALF_TONES[letter] + (mark == "#" and 1 or mark == "b" and -1 or 0) + (tonumber(octave) + 1) * 12
  return 440 * 2 ^ ((half - 69) / 12)
end

return function(new, random)
  local synth = {}

  -- One tone after another into the same samples. Noise is a random value held as long as its pitch says.
  function synth.sound(tones)
    local length = 0
    for _, tone in ipairs(tones) do length = math.max(length, tone[4] + (tone[6] or 0)) end
    local last = math.max(1, math.floor(length * RATE)) - 1
    local data = new(last + 1, RATE)
    for _, tone in ipairs(tones) do
      local wave, from, to, seconds, loud, after = tone[1], tone[2], tone[3], tone[4], tone[5], tone[6] or 0
      local count, start = math.floor(seconds * RATE), math.floor(after * RATE)
      local shape, turn, held = waves[wave], 0, 0
      for i = 0, count - 1 do
        local along = i / count
        turn = turn + (from + (to - from) * along) / RATE
        if turn >= 1 then
          turn = turn - math.floor(turn)
          if not shape then held = random() * 2 - 1 end
        end
        local value = shape and shape[math.floor(turn * STEPS)] or held
        local loudness = loud * (1 - along) * math.min(1, i / 60) -- 60 samples in, against a click
        local at = start + i
        if at <= last then data:setSample(at, math.max(-1, math.min(1, data:getSample(at) + value * loudness))) end
      end
    end
    return data
  end

  -- The tune as a list of { start, seconds, hertz, voice }, and how long all of it is.
  function synth.score(music)
    local beat, list = 60 / music.tempo, {}
    for v, voice in ipairs(music.voices) do
      local at, last = 0, nil
      for note in string.gmatch(voice.line, "%S+") do
        if note == "-" then
          if last then last.seconds = last.seconds + beat / voice.notes end
        elseif note == "." then
          last = nil
        else
          last = { start = at * beat / voice.notes, seconds = beat / voice.notes, hertz = pitch(note), voice = voice }
          list[#list + 1] = last
        end
        at = at + 1
      end
      if at ~= music.beats * voice.notes then
        error(string.format("content/music.lua: voice %d has %d notes instead of %d", v, at, music.beats * voice.notes))
      end
    end
    return list, music.beats * beat
  end

  -- Gives a function that works on the tune for about `seconds` each time and gives the samples once it is done.
  -- A slow phone needs some seconds for all of it, and nobody should notice.
  function synth.tune(music, clock)
    local score, length = synth.score(music)
    local count, tail = math.floor(length * TUNE_RATE), math.floor(0.25 * TUNE_RATE)
    local data = new(count, TUNE_RATE)
    local stop_at = 0
    local work = coroutine.wrap(function()
      for _, note in ipairs(score) do
        local shape, loud = waves[note.voice.wave], note.voice.loud
        local start, held = math.floor(note.start * TUNE_RATE), math.floor(note.seconds * TUNE_RATE)
        local turn, step = 0, note.hertz / TUNE_RATE
        for i = 0, held + tail - 1 do
          turn = turn + step
          if turn >= 1 then turn = turn - 1 end
          local loudness = loud * math.min(1, i / 160) * (0.35 + 0.65 * math.exp(-i / (0.4 * TUNE_RATE)))
          if i > held then loudness = loudness * (1 - (i - held) / tail) end
          -- What still sounds at the end goes on at the beginning, so that nobody hears the seam.
          local at = (start + i) % count
          data:setSample(at, data:getSample(at) + shape[math.floor(turn * STEPS)] * loudness)
          if i % 256 == 0 and clock() > stop_at then coroutine.yield(nil) end
        end
      end
      return data
    end)
    return function(seconds)
      stop_at = clock() + seconds
      return work()
    end
  end

  return synth
end
