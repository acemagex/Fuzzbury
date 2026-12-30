-- Plays the sounds and the radio's tune, each with a volume of its own.
--
-- Everything is whole in memory ("static"). Then a loop is the sound system's own business, and it stays
-- even when the game is busy. For real music, minutes long, that is too much memory: about 10 MB a minute.
-- It can be read bit by bit ("stream"), which kept up on the web page as well (knowledge/technical/game.md).

local SLICE = 0.004 -- seconds of work on the tune in one step

return function(load, clock, say)
  local sounds, music = load("content.sounds"), load("content.music")
  local function new(count, rate) return love.sound.newSoundData(count, rate, 16, 1) end
  local synth = load("love2d.synth")(new, love.math.random)
  local sound = {}
  local volumes = { effects = 0, music = 0 }
  local made, asked = {}, {}
  local tune, work

  -- To the ear, half the volume is much less than half the strength.
  local function strength(volume) return volume ^ 1.6 end

  local function source(recipe)
    if not made[recipe] then made[recipe] = love.audio.newSource(synth.sound(recipe), "static") end
    return made[recipe]
  end

  -- A higher `pitch` is a smaller pet.
  function sound.play(name, pitch)
    local species = string.match(name, "^voice%-(.+)$")
    local recipe = species and load("content.species." .. species).voice or sounds[name] or error("content/sounds.lua has no " .. name)
    if volumes.effects == 0 then return end
    local one = source(recipe)
    one:stop()
    one:setPitch(pitch)
    one:setVolume(strength(volumes.effects))
    one:play()
    asked[name] = one
  end

  function sound.volume(kind, volume)
    volumes[kind] = volume
    if kind ~= "music" then return end
    if tune then
      tune:setVolume(strength(volume))
      if volume == 0 then
        tune:pause()
      elseif not tune:isPlaying() then
        tune:play()
        asked.radio = tune
      end
    end
  end

  -- Once a picture: makes what isn't there yet, a little at a time.
  function sound.update()
    if volumes.music > 0 and not tune then
      work = work or synth.tune(music, clock)
      local data = work(SLICE)
      if data then
        work, tune = nil, love.audio.newSource(data, "static")
        tune:setLooping(true)
        sound.volume("music", volumes.music)
        say("[music] %.2f s, looping", data:getDuration())
      end
    else
      for _, recipe in pairs(sounds) do
        if not made[recipe] then
          source(recipe)
          break
        end
      end
    end
    for name, one in pairs(asked) do -- whether it really plays, for the tests
      if one:tell() > 0 then
        asked[name] = nil
        say("[sound] %s", name)
      elseif not one:isPlaying() then -- no speaker, or the game was too busy to see it play
        asked[name] = nil
        say("[no sound] %s", name)
      end
    end
  end

  -- When nobody sees the game, nobody should hear it either.
  local paused
  function sound.rest() paused = love.audio.pause() end
  function sound.wake()
    if paused then love.audio.play(paused) end
    paused = nil
  end

  return sound
end
