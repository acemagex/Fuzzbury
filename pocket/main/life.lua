-- One pet's life on a pocket board: the only place here that speaks with core/.
-- rules.c hands in `built_in` and `chance`, and calls what this file gives back.

local built_in, chance = ...

package.searchers[2] = function(name)
  local path = (name == "core" and "core/init" or string.gsub(name, "%.", "/")) .. ".lua"
  local text = built_in(path)
  if not text then return "no file built in: " .. path end
  return assert(load(text, "@" .. path, "t"))
end

local core = require("core")
local life = {}
local home, pet

function life.start(now)
  home = core.household.new(core.household.new_hand(chance))
  local about = { species = "dog", coat = "honey", personality = "lively", name = "Bo" }
  pet = core.household.adopt(home, about, now, chance)
end

function life.step(now)
  return core.pet.step(pet, now, chance)
end

function life.look()
  return pet.species, pet.coat, core.pet.age(pet), core.pet.mood(pet)
end

local function tell(when)
  local levels = {}
  for i, need in ipairs(core.pet.needs) do
    levels[i] = string.format("%s %.0f%%", need, core.pet.level(pet, need) * 100)
  end
  print(string.format("PET %s: %s, %s, %s, %d poops, %d coins", when, core.pet.age(pet), core.pet.mood(pet),
    table.concat(levels, " "), pet.poops, core.household.coins(home)))
end

-- A day alone, then a visit, then saved and read again.
function life.day(now)
  tell("new")
  local moments = 0
  for minute = 1, 24 * 60 do
    if life.step(now + minute * 60) then moments = moments + 1 end
  end
  tell("a day later")
  print("PET idle moments that day: " .. moments)
  for _, care in ipairs({ "feed", "play", "nap", "wash", "stroke" }) do core.household.care(home, pet, care) end
  while core.household.clean_up(home, pet) do end
  tell("after a visit")

  local text = core.save.write(home)
  local again = assert(core.save.read(text, home.hand))
  assert(core.save.write(again) == text, "the save came back different")
  print("PET saved in " .. #text .. " bytes, and read back the same")
end

return life
