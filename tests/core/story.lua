-- Sixty lives that every Lua has to tell alike: the same pets, deeds, times and chances.
-- tools/test-core.js compares the lines, which hold the checksum of each save. So when all Luas
-- agree, each has also opened, letter for letter, the saves that the others wrote.

return function(T)
  local core = T.load_core()
  local numbers, pet, household, save = core.numbers, core.pet, core.household, core.save
  local digits = T.plain.digits

  local MINUTE, DAY = 60, 86400
  local KINDS = { "calm", "lively", "curious", "dreamy", "not known" }
  local CARES = { "feed", "play", "nap", "wash", "stroke" }
  local NAMES = { "Mo", "Flo", "Jo", "Zo\195\171" }

  local story = {}
  local function tell(text) story[#story + 1] = text end

  local function open(text, hand)
    local h, why, more = save.read(text, hand)
    if not h then error(why .. ": " .. more) end
    return h
  end

  for life = 1, 60 do
    local random = T.chance(life)
    local function roll(sides) return 1 + math.floor(random() * 4096) % sides end

    -- What a player sees and no save holds, as one number.
    local watched = 0
    local function watch(text)
      for i = 1, #text do watched = (watched * 31 + string.byte(text, i)) % 65521 end
    end

    local function do_something(h, p, now)
      local dice = roll(20)
      if dice <= 10 then watch(digits(household.care(h, p, CARES[roll(5)]) or 9))
      elseif dice <= 13 then household.clean_up(h, p)
      elseif dice == 14 then household.rename(h, p, NAMES[roll(4)], now)
      elseif dice == 15 then household.earn(h, roll(9))
      elseif dice == 16 then household.spend(h, roll(9))
      elseif dice == 17 then household.turn_young(h, p)
      elseif dice == 18 then pet.step(p, now - 2 * DAY, random) end
    end

    local function play(h, now, steps)
      for _ = 1, steps do
        now = now + (roll(8) == 1 and roll(1200) * MINUTE or roll(400))
        for _, id in ipairs(T.plain.keys(h.pets)) do -- `pairs` has another order in every Lua
          local p = h.pets[id]
          watch(pet.step(p, now, random) or "-")
          watch(pet.mood(p) .. pet.age(p))
          if roll(6) == 1 then do_something(h, p, now) end
        end
      end
      return now
    end

    local now = 365 * DAY + roll(4096)
    local a = household.new(household.new_hand(random))
    local bo = household.adopt(a, { species = "dog", coat = "brown", personality = KINDS[1 + life % 5], name = "Bo" }, now, random)
    if life % 3 == 0 then
      household.adopt(a, { species = "snail", coat = "blue", personality = KINDS[roll(5)], name = "Puff" }, now, random)
    end
    if life % 4 == 0 then -- old enough to turn young again
      for _ = 1, 33 do
        now = now + DAY
        pet.step(bo, now, random)
        household.care(a, bo, "stroke")
      end
    end
    local steps = 5 + life % 7 * 30
    now = play(a, now, steps)
    local half = save.write(a)

    -- Two devices open the save, go on apart, and meet again.
    local b, c = open(half, household.new_hand(random)), open(half, household.new_hand(random))
    local later = math.max(play(b, now, steps), play(c, now, steps))
    for _, note in ipairs(household.merge(b, c, later)) do watch(note.kept .. note.gave_way) end
    local whole = save.write(b)

    local p = b.pets[bo.id]
    local needs = {}
    for i, need in ipairs(numbers.needs) do needs[i] = need.name .. " " .. digits(p[need.name]) end
    tell("life " .. digits(life) .. ": " .. pet.age(p) .. " " .. digits(p.lives) .. ", " .. pet.mood(p) .. ", " .. table.concat(needs, ", ")
      .. ", grown " .. digits(p.grown) .. ", poop in " .. digits(p.poop_in) .. ", coins " .. digits(household.coins(b))
      .. ", watched " .. digits(watched)
      .. ", first " .. string.match(half, "(sum [0-9 ]+)\n$") .. ", then " .. string.match(whole, "(sum [0-9 ]+)\n$"))
    if life == 1 then
      for line in string.gmatch(half .. whole, "[^\n]+") do tell("  " .. line) end
    end
  end
  return story
end
