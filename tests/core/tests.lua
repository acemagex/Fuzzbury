-- What core/ promises. Each test's name is the promise.

return function(T)
  local test, note, chance = T.test, T.note, T.chance
  local core = T.load_core()
  local numbers, pet, household, save = core.numbers, core.pet, core.household, core.save

  local MINUTE, HOUR, DAY = 60, 3600, 86400
  local START = 365 * DAY
  local FLOOR = numbers.floor / 100

  local function same(got, wanted, what)
    if got ~= wanted then
      error((what or "value") .. " is " .. tostring(got) .. ", not " .. tostring(wanted), 2)
    end
  end
  local function yes(true_or_not, what)
    if not true_or_not then error(what, 2) end
  end
  local function near(got, wanted, what)
    if math.abs(got - wanted) > 0.001 then
      error((what or "value") .. " is " .. tostring(got) .. ", not about " .. tostring(wanted), 2)
    end
  end

  local BO = { species = "dog", coat = "brown", personality = "curious", name = "Bo" }
  local function begin(seed, hand)
    local random = chance(seed or 7)
    local h = household.new(hand or "one")
    return h, household.adopt(h, BO, START, random), random
  end
  local function only(h)
    local _, p = next(h.pets)
    return p
  end
  -- A second device: the same household under another hand.
  local function copy(h, hand)
    local c, why, more = save.read(save.write(h), hand)
    if not c then error(tostring(why) .. ": " .. tostring(more), 2) end
    return c, only(c)
  end
  local function merged(a, b, now)
    local m = copy(a, "merged")
    local notes, why = household.merge(m, (copy(b)), now)
    if not notes then error(why, 2) end
    return m, notes
  end
  local function care_for_all(h, p)
    household.care(h, p, "feed")
    household.care(h, p, "play")
    household.care(h, p, "nap")
    household.care(h, p, "wash")
  end

  -- Needs and moods -----------------------------------------------------------------------------

  test("needs sink slowly and stop above empty", function()
    local _, p, random = begin()
    local before = pet.level(p, "food")
    pet.step(p, START + HOUR, random)
    local after = pet.level(p, "food")
    yes(after < before and before - after < 0.05, "an hour took " .. (before - after) .. " of the food")
    pet.step(p, START + 90 * DAY, random)
    for _, need in ipairs(pet.needs) do near(pet.level(p, need), FLOOR, need) end
  end)

  test("one big step gives the same as many small ones", function()
    local _, a, random = begin()
    local _, b = begin()
    for minute = 1, 20 * 60 do pet.step(a, START + minute * MINUTE, random) end
    pet.step(b, START + 20 * HOUR, random)
    for _, need in ipairs(pet.needs) do same(a[need], b[need], need) end
    same(a.grown, b.grown, "age")
  end)

  test("a pet left alone for a month is grumpy, and nothing is lost", function()
    local h, p, random = begin()
    household.earn(h, 20)
    local id = p.id
    pet.step(p, START + 30 * DAY, random)
    same(pet.mood(p), "grumpy")
    for _, need in ipairs(pet.needs) do near(pet.level(p, need), FLOOR, need) end
    same(p.poops, numbers.poop.most, "poops")
    same(household.coins(h), 20, "coins")
    same(h.pets[id].name, "Bo")
    same(pet.age(p), "baby", "it waited with growing up: age")
    care_for_all(h, p)
    yes(pet.mood(p) ~= "grumpy", "one round of care didn't cheer it up")
  end)

  test("the lowest need gives the mood", function()
    local _, p = begin()
    local function set(food, fun, rest, clean)
      local all = { food = food, fun = fun, rest = rest, clean = clean }
      for _, need in ipairs(numbers.needs) do p[need.name] = math.floor(need.lasts * all[need.name] / 100) end
      return pet.mood(p)
    end
    same(set(90, 90, 90, 90), "happy")
    same(set(90, 50, 90, 90), "content")
    same(set(20, 90, 90, 90), "hungry")
    same(set(90, 20, 90, 90), "bored")
    same(set(90, 90, 20, 30), "sleepy")
    same(set(90, 90, 90, 20), "grubby")
    same(set(20, 20, 90, 20), "grumpy")
  end)

  test("care fills a need, and a pet that has enough declines", function()
    local h, p, random = begin()
    pet.step(p, START + DAY, random)
    local before = pet.level(p, "food")
    same(household.care(h, p, "feed"), numbers.cares.feed.coins, "coins for the first meal")
    near(pet.level(p, "food"), before + numbers.cares.feed.gives / 100, "food")
    household.care(h, p, "feed")
    household.care(h, p, "feed")
    same(pet.level(p, "food"), 1, "food")
    local coins, changes = household.coins(h), household.changes(h)
    same(household.care(h, p, "feed"), nil, "a meal for a full pet")
    same(household.coins(h), coins, "coins")
    same(household.changes(h), changes, "changes")
    yes(household.care(h, p, "stroke"), "stroking has to be welcome always")
    yes(not pcall(household.care, h, p, "kick"), "an unknown care has to be an error")
  end)

  -- Ages ----------------------------------------------------------------------------------------

  local function grow(h, p, random, from, days)
    for day = 1, days do
      pet.step(p, from + day * DAY, random)
      household.care(h, p, "stroke")
    end
    return from + days * DAY
  end

  test("a pet grows from baby to adult to elder, and turns young only when the player wants it", function()
    local h, p, random = begin()
    local now = grow(h, p, random, START, 2)
    same(pet.age(p), "baby")
    now = grow(h, p, random, now, 1)
    same(pet.age(p), "adult")
    same(household.turn_young(h, p), nil, "turning young as an adult")
    now = grow(h, p, random, now, 25)
    same(pet.age(p), "elder")
    same(pet.can_turn_young(p), false, "right after becoming an elder")
    now = grow(h, p, random, now, 40)
    same(pet.age(p), "elder", "without being asked it stays")
    household.earn(h, 9)
    local coins = household.coins(h)
    yes(household.turn_young(h, p), "an elder has to be able to turn young")
    same(pet.age(p), "baby")
    same(p.lives, 2, "lives")
    same(p.name, "Bo")
    same(household.coins(h), coins, "coins")
    same(household.turn_young(h, p), nil, "turning young twice")
  end)

  -- Poop ----------------------------------------------------------------------------------------

  test("poop comes now and then, never piles up, and goes with a tap", function()
    local h, p, random = begin()
    local came, last, shortest = 0, START, DAY
    for minute = 1, 30 * 24 * 60 do
      local now = START + minute * MINUTE
      pet.step(p, now, random)
      if p.poops == 1 then
        came = came + 1
        shortest = math.min(shortest, now - last)
        last = now
        same(household.clean_up(h, p), numbers.poop.coins, "coins for cleaning")
        same(p.poops, 0, "poops")
      end
    end
    yes(came >= 50 and came <= 145, came .. " poops in a month")
    yes(shortest >= numbers.poop.shortest, "only " .. shortest .. " seconds between two")
    same(household.clean_up(h, p), nil, "cleaning a clean floor")
  end)

  -- Idling --------------------------------------------------------------------------------------

  test("idle pauses are long and varied, and no moment comes twice in a row", function()
    local function watch(personality)
      local random = chance(11)
      local p = pet.new({ species = "cat", coat = "grey", personality = personality, name = "" }, "one", 1, START, random)
      local pauses, seen, kinds, last, last_moment = 0, {}, 0, START + 1, nil
      local shortest, longest = DAY, 0
      for second = 1, DAY do
        local moment = pet.step(p, START + second, random)
        if moment then
          yes(moment ~= last_moment, moment .. " came twice in a row")
          last_moment = moment
          if second > 1 then
            local pause = START + second - last
            shortest, longest, pauses = math.min(shortest, pause), math.max(longest, pause), pauses + 1
          end
          last = START + second
          if not seen[moment] then seen[moment], kinds = true, kinds + 1 end
        end
      end
      same(kinds, #numbers.idle.moments, "kinds of moments in a day")
      yes(longest >= 5 * shortest, "pauses only from " .. shortest .. " to " .. longest .. " seconds")
      return DAY / pauses, shortest, longest
    end
    local lively, shortest = watch("lively")
    local calm, _, longest = watch("calm")
    yes(shortest >= 14, "a pause of only " .. shortest .. " seconds")
    yes(lively > 45 and calm > 1.5 * lively, "on average " .. lively .. " and " .. calm .. " seconds")
    watch("not known to this version")
    note(string.format("idle pauses: %d to %d s; on average %d s for a lively pet, %d s for a calm one",
      shortest, longest, math.floor(lively), math.floor(calm)))
  end)

  -- A month of play -----------------------------------------------------------------------------

  test("a month of play, second by second", function()
    local h, p, random = begin(3)
    local started = os.clock()
    local step, mood, age = pet.step, pet.mood, pet.age
    local order = { baby = 1, adult = 2, elder = 3 }
    local oldest, moments, moods, earned = 1, 0, {}, 0
    for second = 1, 30 * DAY do
      if step(p, START + second, random) then moments = moments + 1 end
      if second % HOUR == 0 then
        local now_mood = mood(p)
        moods[now_mood] = (moods[now_mood] or 0) + 1
        yes(order[age(p)] >= oldest, "it grew younger by itself")
        oldest = order[age(p)]
        for _, need in ipairs(pet.needs) do
          local level = pet.level(p, need)
          yes(level >= FLOOR - 0.001 and level <= 1, need .. " is " .. level)
        end
        yes(p.poops <= numbers.poop.most, p.poops .. " poops")
        local hour = second / HOUR % 24
        if hour == 8 or hour == 18 then -- the player looks in twice a day
          for _, what in ipairs({ "feed", "play", "nap", "wash", "stroke" }) do
            earned = earned + (household.care(h, p, what) or 0)
          end
          while p.poops > 0 do earned = earned + household.clean_up(h, p) end
        end
      end
    end
    same(pet.age(p), "elder", "after 30 days")
    same(household.coins(h), earned, "coins")
    same(moods.grumpy, nil, "grumpy hours with two visits a day")
    yes((moods.happy or 0) > 360, "happy for only " .. (moods.happy or 0) .. " of 720 hours")
    for _, value in pairs(p) do
      yes(type(value) ~= "number" or value < 2147483648, "a number too large for a pocket board: " .. tostring(value))
    end
    same(save.write((copy(h))), save.write(h), "the save")
    note(string.format("a month of play, 2592000 steps: %.1f s; happy %d%% of the time, %d coins, %d idle moments a day",
      os.clock() - started, math.floor((moods.happy or 0) / 7.2), earned, math.floor(moments / 30)))
  end)

  -- The clock -----------------------------------------------------------------------------------

  test("a clock set backwards takes nothing and stops nothing", function()
    local h, p, random = begin()
    pet.step(p, START + 10 * HOUR, random)
    care_for_all(h, p)
    local food, grown, poops = p.food, p.grown, p.poops
    pet.step(p, START - 200 * DAY, random)
    same(p.food, food, "food")
    same(p.grown, grown, "age")
    same(p.poops, poops, "poops")
    pet.step(p, START - 200 * DAY + HOUR, random) -- life goes on from the new time
    same(p.food, food - HOUR, "food an hour later")
    same(p.grown, grown + HOUR, "age an hour later")
  end)

  test("a clock far ahead, never set or broken does no harm", function()
    for _, now in ipairs({ START + 20000 * DAY, 1e300, 1 / 0, 0 / 0, -5, 0, -1767225600 }) do
      local h, p, random = begin()
      pet.step(p, now, random)
      household.care(h, p, "stroke")
      household.rename(h, p, "Mo", now)
      yes(p.grown <= numbers.age.company, "it grew up in one jump")
      local c, q = copy(h, "one")
      yes(c and q.name == "Mo", "the save can't be opened after a clock of " .. tostring(now))
      local food = q.food
      pet.step(q, START, random)
      pet.step(q, START + HOUR, random)
      yes(q.seen == START + HOUR and q.food <= food, "it didn't go on")
    end
  end)

  -- Coins ---------------------------------------------------------------------------------------

  test("coins are earned and spent, and never owed", function()
    local h = household.new("one")
    same(household.coins(h), 0, "coins")
    same(household.earn(h, 12), 12)
    same(household.spend(h, 13), nil, "spending more than there is")
    same(household.spend(h, 5), true)
    same(household.coins(h), 7, "coins")
    same(household.changes(h), 2, "changes")
    for _, wrong in ipairs({ 0, -3, 1.5, "7", 1 / 0 }) do
      yes(not pcall(household.earn, h, wrong), "earned " .. tostring(wrong))
      yes(not pcall(household.spend, h, wrong), "spent " .. tostring(wrong))
    end
    same(household.coins(h), 7, "coins")
  end)

  -- Saves ---------------------------------------------------------------------------------------

  local function with_sum(body)
    local a, b = 1, 0
    for i = 1, #body do
      a = (a + string.byte(body, i)) % 65521
      b = (b + a) % 65521
    end
    return body .. string.format("sum %.0f %.0f\n", a, b)
  end

  test("a save opens as it was, whatever the pet is called", function()
    for _, name in ipairs({ "Bo", "", " ", "Mo Mo", "Zo\195\171", "100%", "a\nsum 1 1\n", "%20", "\0" }) do
      local h, p, random = begin()
      household.rename(h, p, name, START + 1)
      pet.step(p, START + 1.75, random) -- a clock with parts of a second
      care_for_all(h, p)
      household.earn(h, 3.0)
      local text = save.write(h)
      local c, q = copy(h, "one")
      same(q.name, name, "the name")
      same(save.write(c), text, "the text of the save")
      same(household.coins(c), household.coins(h), "coins")
      same(household.changes(c), household.changes(h), "changes")
    end
  end)

  -- Version 1 as it was written on 2026-12-29. This file never changes.
  local OLD = T.read_file("tests/core/saves/version-1.txt")
  local function is_the_old_one(h)
    local p = only(h)
    same(p.name, "Zo\195\171 B", "the name")
    same(p.species, "dog")
    same(p.lives, 2, "lives")
    same(p.poops, 1, "poops")
    same(household.coins(h), 49, "coins")
    same(household.changes(h), 77, "changes")
  end

  test("an old save opens in today's version", function()
    local h, why, more = save.read(OLD, "one")
    yes(h, tostring(why) .. ": " .. tostring(more))
    is_the_old_one(h)
    pet.step(only(h), only(h).seen + HOUR, chance(1))
  end)

  test("an old save with a forgiven debt: two devices of one home, and two homes", function()
    -- Written by version 1 on 2026-12-30. This file never changes either.
    local old = T.read_file("tests/core/saves/version-1-forgiven.txt")
    local function open(text, hand)
      local h, why, more = save.read(text, hand)
      yes(h, tostring(why) .. ": " .. tostring(more))
      return h
    end
    local h, later = open(old, "one"), open(old, "two")
    same(only(h).name, "Mo", "the name")
    same(household.coins(h), 30, "coins")
    household.earn(later, 5)
    for _, pair in ipairs({ { h, later }, { later, h } }) do
      same(household.coins((merged(pair[1], pair[2], START))), 35, "coins of one home")
    end
    -- One of them had met a third device before the update. It is still the same debt.
    local met = with_sum(string.match(old, "^(.*\n)sum ")
      .. "hand zaaaaaaa deeds 1\nhand zaaaaaaa earned 4\nhand zaaaaaaa spent 0\n")
    for _, pair in ipairs({ { old, met }, { met, old } }) do
      same(household.coins((merged(open(pair[1], "one"), open(pair[2], "two"), START))), 34, "coins with a third device")
    end
    -- A separate home with the same story: other devices, another pet.
    local body = string.gsub(string.match(old, "^(.*\n)sum "), "[a-z0-9]+", {
      an934974 = "bn934974", kzzdfeey = "azzdfeey", ["5kzjcpgy"] = "6kzjcpgy",
    })
    local separate = open(with_sum(body), "three")
    local ab, ba = merged(later, separate, START), merged(separate, later, START)
    same(household.coins(ab), 65, "coins of two homes")
    same(save.write(ab), save.write(ba), "the merged save")
    same(save.write((merged(ab, h, START))), save.write(ab), "merged again")
  end)

  test("an old save opens in a newer version, and the newer one stays closed in the old", function()
    -- Two versions on: pets get a fifth need, then the coats get other names.
    local more = {}
    for key, value in pairs(numbers) do more[key] = value end
    more.needs = {}
    for i, need in ipairs(numbers.needs) do more.needs[i] = need end
    more.needs[5] = { name = "warmth", lasts = 50 * HOUR, mood = "chilly" }
    local steps = {}
    for i = 1, save.version - 1 do steps[i] = function() end end
    steps[save.version] = function(raw)
      for _, p in pairs(raw.pet) do p.warmth = "150000" end
    end
    steps[save.version + 1] = function(raw)
      for _, p in pairs(raw.pet) do p.coat = "new_" .. p.coat end
    end
    local newer = T.load_core({ ["core.numbers"] = more, ["core.upgrades"] = function() return steps end })
    same(newer.save.version, save.version + 2, "the version")

    local today = save.write((save.read(OLD)))
    local h, why, details = newer.save.read(today, "one")
    yes(h, tostring(why) .. ": " .. tostring(details))
    is_the_old_one(h)
    local p = only(h)
    same(newer.pet.level(p, "warmth"), 150000 / (50 * HOUR), "the new need")
    same(p.coat, "new_brown", "both steps ran: coat")

    local kept, reason = save.read(newer.save.write(h), "one")
    same(kept, nil)
    same(reason, "newer")
  end)

  test("a damaged save is refused with a reason, never opened wrong and never a crash", function()
    local h, p, random = begin()
    pet.step(p, START + DAY, random)
    care_for_all(h, p)
    local text = save.write(h)
    local reason = "damaged"
    local function refused(damaged, how)
      local fine, got, why = pcall(save.read, damaged, "one")
      yes(fine, how .. ": it crashed with " .. tostring(got))
      same(got, nil, how .. ": the save")
      same(why, reason, how .. ": the reason")
    end
    refused(nil, "no file")
    refused("", "an empty file")
    refused(string.rep("\0", 500), "a file of zeros")
    for i = 0, #text - 1 do refused(string.sub(text, 1, i), "cut off after " .. i) end
    for i = 1, #text do
      local other = string.char((string.byte(text, i) + 1 + i % 254) % 256)
      if other ~= string.sub(text, i, i) then
        refused(string.sub(text, 1, i - 1) .. other .. string.sub(text, i + 1), "letter " .. i .. " changed")
      end
    end
    -- The sum is right, but the lines are not: made by a mistake, not by a broken disk.
    reason = "unknown"
    local lines = {}
    for line in string.gmatch(string.match(text, "^(.*\n)sum "), "[^\n]*\n") do lines[#lines + 1] = line end
    local function rebuilt(change)
      local all = {}
      for i, line in ipairs(lines) do all[i] = change(i, line) end
      return with_sum(table.concat(all))
    end
    same(rebuilt(function(_, line) return line end), text, "the save put together again")
    for at, line in ipairs(lines) do
      if not string.find(line, "^given ") then -- one of those less is a save too
        refused(rebuilt(function(i, l) return i == at and "" or l end), "without " .. line)
      end
      refused(rebuilt(function(i, l) return i == at and l .. l or l end), "twice " .. line)
      if string.find(line, " [0-9]+\n$") and not string.find(line, " name ") then
        for _, wrong in ipairs({ "-1", "1.5", "1e9", "99999999999", "" }) do
          refused(rebuilt(function(i, l) return i == at and string.gsub(l, " [0-9]+\n$", " " .. wrong .. "\n") or l end),
            wrong .. " in " .. line)
        end
      end
    end
    refused(rebuilt(function(i, l) return i == 2 and l .. "pet nobody name Bo\n" or l end), "half a pet")
  end)

  test("with a damaged save, the copy from before still opens", function()
    local h, p, random = begin()
    local before = save.write(h)
    pet.step(p, START + HOUR, random)
    care_for_all(h, p)
    local after = save.write(h)
    same(save.read(string.sub(after, 1, 200), "one"), nil)
    local back = save.read(before, "two")
    same(only(back).name, "Bo")
  end)

  -- Two devices ---------------------------------------------------------------------------------

  local function synced()
    local a, _, random = begin()
    household.earn(a, 10)
    pet.step(only(a), START + 20 * HOUR, random)
    return a, copy(a, "two")
  end
  local LATER = START + 26 * HOUR

  test("two devices: whatever each did is kept, whoever merges first", function()
    local a, b, q = synced()
    local p, random = only(a), chance(5)
    yes(p.poops >= 1, "the test needs a poop")
    pet.step(p, START + 21 * HOUR, random)
    household.care(a, p, "feed")
    household.care(a, p, "play")
    household.spend(a, 4)
    pet.step(q, START + 23 * HOUR, random)
    household.care(b, q, "wash")
    while q.poops > 0 do household.clean_up(b, q) end
    household.rename(b, q, "Mo", START + 23 * HOUR)

    local ab, notes = merged(a, b, LATER)
    local ba, notes_too = merged(b, a, LATER)
    same(save.write(ab), save.write(ba), "the merged save")
    same(#notes + #notes_too, 0, "names that gave way")

    local m = only(ab)
    pet.bring(p, LATER)
    pet.bring(q, LATER)
    same(m.food, p.food, "food, from the one that fed")
    same(m.fun, p.fun, "fun, from the one that played")
    same(m.clean, q.clean, "clean, from the one that washed")
    same(m.poops, 0, "poops, cleaned up by one")
    same(m.name, "Mo", "the name, given by one")
    same(household.coins(ab), household.coins(a) + household.coins(b) - 10, "coins, the first 10 only once")
    same(household.changes(ab), household.changes(a) + household.changes(b) - 2, "changes")
  end)

  test("two devices: two meals are two meals, but not one from last week", function()
    local a, b, q = synced()
    local p, random = only(a), chance(5)
    pet.step(p, START + 21 * HOUR, random)
    pet.step(q, START + 21 * HOUR, random)
    local food = pet.level(p, "food")
    household.care(a, p, "feed")
    household.care(b, q, "feed")
    local m = only((merged(a, b, START + 21 * HOUR)))
    near(pet.level(m, "food"), food + 2 * numbers.cares.feed.gives / 100, "food")

    -- A meal that one side digested long ago fills nobody up on the other.
    local c, d, s = synced()
    local r = only(c)
    household.care(c, r, "feed")
    pet.step(r, START + 12 * DAY, random)
    pet.step(s, START + 12 * DAY, random)
    near(pet.level(only((merged(c, d, START + 12 * DAY))), "food"), FLOOR, "food")
  end)

  test("two devices: both spend the same coins, both keep what they bought, nobody owes", function()
    local a, b = synced()
    yes(household.spend(a, 8) and household.spend(b, 9), "each has 10 coins")
    local ab, ba = merged(a, b, LATER), merged(b, a, LATER)
    same(save.write(ab), save.write(ba), "the merged save")
    same(household.coins(ab), 0, "coins")
    household.earn(ab, 5)
    same(household.coins(ab), 5, "coins earned afterwards")
    same(household.coins((copy(ab))), 5, "coins after loading")
  end)

  -- A home whose two devices spent the same 10 coins: 7 were forgiven. Then one of them earned `more`.
  local function forgiven_home(name, more)
    local a = household.new(name .. "1")
    household.earn(a, 10)
    local b = copy(a, name .. "2")
    yes(household.spend(a, 8) and household.spend(b, 9), "each has 10 coins")
    a = copy(merged(a, b, START), name .. "1")
    same(household.coins(a), 0, "coins after the debt")
    household.earn(a, more)
    return a, b
  end

  test("two homes that join keep all coins of both, also after a forgiven debt", function()
    local a, old_a = forgiven_home("a", 30)
    local b, old_b = forgiven_home("b", 20)
    local ab, ba = merged(a, b, LATER), merged(b, a, LATER)
    same(household.coins(ab), 50, "coins")
    local text = save.write(ab)
    same(save.write(ba), text, "the merged save")
    for _, again in ipairs({ a, b, old_a, old_b, ba }) do
      same(save.write((merged(ab, again, LATER))), text, "merged again")
      same(save.write((merged(again, ab, LATER))), text, "merged back")
    end
    -- Every Lua has to write these lines alike.
    yes(string.find(text, "^fuzzbury %d+\npurse a1 forgiven 7\npurse b1 forgiven 7\nhand a1 "), "other lines: " .. text)

    -- Only one of them had a debt, or one has nothing at all yet.
    local c = household.new("c1")
    household.earn(c, 5)
    same(household.coins((merged(a, c, LATER))), 35, "coins with a home that never owed")
    same(save.write((merged(household.new("d1"), a, LATER))), save.write(a), "the save on a new device")
    same(save.write((merged(a, household.new("d1"), LATER))), save.write(a), "the save after a new device")
  end)

  test("two homes that join keep all coins, also when a debt comes to light only afterwards", function()
    -- One device joins with b while two others of its home still spend the same coins.
    local a = household.new("a1")
    household.earn(a, 10)
    local a2, a3 = copy(a, "a2"), copy(a, "a3")
    local b, c = forgiven_home("b", 30), forgiven_home("c", 20)
    local joined = merged(a, b, LATER)
    same(household.coins(joined), 40, "coins")
    yes(household.spend(a2, 8) and household.spend(a3, 9), "each has 10 coins")
    a2 = copy(merged(a2, a3, LATER), "a2")
    household.earn(a2, 30)
    same(household.coins((merged(joined, a2, LATER))), 60, "coins")
    same(save.write((merged(joined, a2, LATER))), save.write((merged(a2, joined, LATER))), "the merged save")

    -- b joined with a on one device, and with c on another.
    local ab, bc = merged(a2, b, LATER), merged(b, c, LATER)
    same(household.coins((merged(ab, bc, LATER))), 80, "coins of three homes")
    same(save.write((merged(bc, ab, LATER))), save.write((merged(ab, bc, LATER))), "the merged save")
  end)

  test("homes that joined share one purse, and a debt there is forgiven once", function()
    local b, c = forgiven_home("b", 30), forgiven_home("c", 30)
    local one = copy(merged(b, c, LATER), "b1")
    local two = copy(one, "c1")
    yes(household.spend(one, 50) and household.spend(two, 40), "each has 60 coins")
    local both = merged(one, two, LATER)
    local text = save.write(both)
    same(household.coins(both), 0, "coins")
    same(save.write((merged(two, one, LATER))), text, "the merged save")
    for _, again in ipairs({ b, c, one, two }) do
      same(save.write((merged(both, again, LATER))), text, "merged again")
      same(save.write((merged(again, both, LATER))), text, "merged back")
    end
    household.earn(both, 5)
    same(household.coins((copy(both))), 5, "coins earned afterwards")

    -- Another device lets a third home in before it hears of the same debt. Only that home's coins come along.
    local a = forgiven_home("a", 10)
    local three = merged(merged(one, a, LATER), two, LATER)
    same(household.coins(three), 0, "coins, since a's 10 paid a part")
    local all = merged(merged(one, two, LATER), three, LATER)
    same(household.coins(all), 10, "coins")
    same(save.write((merged(three, merged(two, one, LATER), LATER))), save.write(all), "the merged save")
  end)

  test("many homes join, 100 lives by chance: every debt is forgiven, and none twice", function()
    local digits, keys = T.plain.digits, T.plain.keys
    -- Homes are digits here: `seen["13"]` is the largest debt that came to light where 1 and 3 had joined.
    -- Tries every choice of these debts in which no home comes twice.
    local function right(seen, groups, at, taken)
      local group = groups[at]
      if not group then return 0 end
      local without = right(seen, groups, at + 1, taken)
      if string.find(taken, "[" .. group .. "]") then return without end
      return math.max(without, seen[group] + right(seen, groups, at + 1, taken .. group))
    end
    for seed = 1, 100 do
      local random = chance(seed * 7919)
      local function roll(sides) return 1 + math.floor(random() * 4096) % sides end
      local life = "life " .. digits(seed) .. ": "
      local devices = {}
      local function add(home, other)
        local d = { hand = "h" .. digits(#devices + 1), homes = { [home] = true }, seen = {} }
        d.purse = other and copy(other.purse, d.hand) or household.new(d.hand)
        devices[#devices + 1] = d
        return d
      end
      for home = 1, 1 + roll(3) do
        local first = add(digits(home))
        household.earn(first.purse, 5 + roll(20))
        for _ = 2, roll(3) do add(digits(home), first) end
      end
      local function related(x, y)
        for home in pairs(y.homes) do if x.homes[home] then return true end end
        return false
      end
      local function meet(x, y)
        local both = not related(x, y) and household.coins(x.purse) + household.coins(y.purse)
        x.purse = copy(merged(x.purse, y.purse, LATER), x.hand)
        same(household.coins(x.purse), both or household.coins(x.purse), life .. "coins of two homes")
        for home in pairs(y.homes) do x.homes[home] = true end
        for group, debt in pairs(y.seen) do x.seen[group] = math.max(x.seen[group] or 0, debt) end
        local debt = 0
        for _, hand in pairs(x.purse.hands) do debt = debt + hand.spent - hand.earned end
        if debt > 0 then
          local group = table.concat(keys(x.homes))
          x.seen[group] = math.max(x.seen[group] or 0, debt)
        end
        same(household.coins(x.purse), right(x.seen, keys(x.seen), 1, "") - debt, life .. "coins")
      end
      for step = 1, 50 do
        local x, y, dice = devices[roll(#devices)], devices[roll(#devices)], roll(20)
        if dice <= 4 then household.earn(x.purse, roll(9))
        elseif dice <= 11 then household.spend(x.purse, roll(20))
        elseif x ~= y and (related(x, y) or (step > 15 and dice <= 13)) then meet(x, y) end
      end
      -- Everybody by way of one of them, as through the cloud. All against all would take a pocket board minutes.
      for i = 2, #devices do meet(devices[1], devices[i]) end
      for i = 2, #devices do meet(devices[i], devices[1]) end
      for _, x in ipairs(devices) do same(save.write(x.purse), save.write(devices[1].purse), life .. "the end") end
    end
  end)

  test("however many homes hang together, their debts are added up quickly and never too low", function()
    -- A core/ that counts how often it adds, and gives up instead of freezing.
    local work = 0
    local counting = {}
    for key, value in pairs(T.plain) do counting[key] = value end
    function counting.add(a, b)
      work = work + 1
      if work > 20000 then error("too much work") end
      return T.plain.add(a, b)
    end
    local other = T.load_core({ ["core.plain"] = counting })
    local function forgiven(debts)
      work = 0
      return other.household.forgiven(debts)
    end

    -- Homes that joined only in pairs, each with the next one. `best` is right: with the last pair or without it.
    local random = chance(50)
    local function coins() return 1 + math.floor(random() * 4096) % 50 end
    local debts, before, best = {}, 0, { [-1] = 0, [0] = 0 }
    local home = T.plain.label(random)
    for pairs_there = 1, 60 do
      local neighbour, debt = T.plain.label(random), coins()
      debts[home .. "+" .. neighbour] = debt
      home = neighbour
      best[pairs_there] = math.max(best[pairs_there - 1], best[pairs_there - 2] + debt)
      local got = forgiven(debts)
      yes(got >= best[pairs_there], "too low with " .. pairs_there .. " pairs")
      yes(got >= before, "less than before with " .. pairs_there .. " pairs")
      if pairs_there <= 15 then same(got, best[pairs_there], "forgiven with " .. pairs_there .. " pairs") end
      before = got
    end

    -- Every group that four homes can form is added up exactly.
    local all_of_four, single = {}, { a = 5, b = 6, c = 7, d = 8 }
    for _, group in ipairs({ "a", "b", "c", "d", "a+b", "a+c", "a+d", "b+c", "b+d", "c+d", "a+b+c", "a+b+d", "a+c+d", "b+c+d", "a+b+c+d" }) do
      all_of_four[group] = single[group] or 1
    end
    all_of_four["a+c"], all_of_four["b+c+d"] = 14, 22
    same(forgiven(all_of_four), 28, "forgiven among four homes")

    -- Shapes that a save made on purpose could have.
    local all_pairs, ring, many = {}, {}, {}
    for i = 1, 40 do
      for j = i + 1, 40 do all_pairs["h" .. i .. "+h" .. j] = 3 end
      ring["h" .. i .. "+h" .. (i % 40 + 1)] = 3
    end
    for i = 1, 600 do many["h" .. coins() .. "+h" .. coins() .. "+x" .. i] = 3 end
    yes(forgiven(all_pairs) >= 60, "too low with all pairs of 40 homes")
    yes(forgiven(ring) >= 60, "too low with a ring of 40 homes")
    yes(forgiven(many) >= 3, "too low with 600 debts")

    -- Such a home opens, joins and spends like any other, and has the same coins after loading.
    local a = household.new("one")
    household.earn(a, 10)
    a.debts = debts
    a = copy(a, "one")
    local b = copy(a, "two")
    same(household.coins(a), 10 + before, "coins")
    yes(household.spend(a, household.coins(a)) and household.spend(b, household.coins(b)), "each spends everything")
    local ab, ba = merged(a, b, LATER), merged(b, a, LATER)
    same(save.write(ab), save.write(ba), "the merged save")
    yes(household.coins(ab) >= 0, "nobody owes")
    same(household.coins((copy(ab))), household.coins(ab), "coins after loading")
  end)

  test("two devices: the later name stays, and the player hears of the other", function()
    local a, b, q = synced()
    household.rename(a, only(a), "Mo", START + 21 * HOUR)
    household.rename(b, q, "Flo", START + 22 * HOUR)
    for _, pair in ipairs({ { a, b }, { b, a } }) do
      local m, notes = merged(pair[1], pair[2], LATER)
      same(only(m).name, "Flo")
      same(#notes, 1, "names that gave way")
      same(notes[1].gave_way, "Mo")
      same(notes[1].kept, "Flo")
    end
    -- In the same second.
    local c, d, s = synced()
    household.rename(c, only(c), "Mo", START + 21 * HOUR)
    household.rename(d, s, "Flo", START + 21 * HOUR)
    same(save.write((merged(c, d, LATER))), save.write((merged(d, c, LATER))), "the merged save")
    -- A clock that is behind doesn't make a new name an old one.
    local m = merged(a, b, LATER)
    household.rename(m, only(m), "Jo", START)
    local all, notes = merged(m, a, LATER)
    same(only(all).name, "Jo")
    same(#notes, 0, "names that gave way")
  end)

  test("two devices: turning young on one, caring on the other", function()
    local a, p, random = begin()
    local now = grow(a, p, random, START, 32)
    local b, q = copy(a, "two")
    yes(household.turn_young(a, p), "it has to be old enough")
    pet.step(p, now + HOUR, random)
    pet.step(q, now + 2 * HOUR, random)
    household.care(b, q, "feed")
    local ab, ba = merged(a, b, now + 3 * HOUR), merged(b, a, now + 3 * HOUR)
    same(save.write(ab), save.write(ba), "the merged save")
    same(pet.age(only(ab)), "baby")
    same(only(ab).lives, 2, "lives")
    pet.bring(q, now + 3 * HOUR)
    same(only(ab).food, q.food, "food")
    -- Both at once is one new life, not two.
    yes(household.turn_young(b, q), "it has to be old enough")
    same(only((merged(a, b, now + 3 * HOUR))).lives, 2, "lives")
  end)

  test("two devices: one with a wrong clock can't undo what the other did", function()
    local a, b, q = synced()
    local random = chance(5)
    pet.step(only(a), START + 400 * DAY, random) -- a year ahead
    household.care(a, only(a), "wash")
    pet.step(q, START + 21 * HOUR, random)
    household.care(b, q, "feed")
    local ab, ba = merged(a, b, START + 21 * HOUR), merged(b, a, START + 21 * HOUR)
    same(save.write(ab), save.write(ba), "the merged save")
    same(only(ab).food, q.food, "food")
    pet.step(only(ab), START + 22 * HOUR, random)
    same(only(ab).food, q.food - HOUR, "food an hour later")
  end)

  test("two devices: a pet that only one has comes along, and a mix-up changes nothing", function()
    local a, b = synced()
    local puff = household.adopt(b, { species = "snail", coat = "blue", personality = "calm", name = "Puff" }, LATER, chance(99))
    local ab, ba = merged(a, b, LATER), merged(b, a, LATER)
    same(save.write(ab), save.write(ba), "the merged save")
    same(ab.pets[puff.id].name, "Puff")
    yes(ab.pets[only(a).id], "the first pet is gone")

    local c, d, s = synced()
    s.species = "cat"
    local before = save.write(c)
    local notes, why = household.merge(c, d, LATER)
    same(notes, nil)
    same(why, "not the same pet")
    same(save.write(c), before, "the save")
  end)

  -- Plays on for a while, by chance.
  local function play_on(h, random, from, hours)
    local p, now = only(h), from
    local names = { "Mo", "Flo", "Jo", "Bo" }
    local whats = { "feed", "play", "nap", "wash", "stroke" }
    for _ = 1, hours do
      now = now + math.floor(random() * 2 * HOUR)
      pet.step(p, now, random)
      local dice = random()
      if dice < 0.5 then household.care(h, p, whats[1 + math.floor(random() * 5)])
      elseif dice < 0.6 then household.clean_up(h, p)
      elseif dice < 0.65 then household.rename(h, p, names[1 + math.floor(random() * 4)], now)
      elseif dice < 0.8 then household.spend(h, 1 + math.floor(random() * 6))
      elseif dice < 0.9 then household.earn(h, 1 + math.floor(random() * 6))
      elseif dice < 0.92 then pet.step(p, now - 3 * DAY, random)
      else household.turn_young(h, p) end
    end
    return now
  end

  test("three devices, 300 lives by chance: always the same end, and nothing lost", function()
    for seed = 1, 300 do
      local random = chance(seed * 7919)
      local a, p = begin(seed, "one")
      local now = grow(a, p, random, START, seed % 40)
      now = play_on(a, random, now, 5)
      local b, c = copy(a, "two"), copy(a, "three")
      local deeds = household.changes(a)
      local last = 0
      for _, h in ipairs({ a, b, c }) do last = math.max(last, play_on(h, random, now, math.floor(random() * 60))) end

      local life = "life " .. seed .. ": "
      local ab, notes = merged(a, b, last)
      local ba, notes_too = merged(b, a, last)
      local text = save.write(ab)
      same(save.write(ba), text, life .. "the other way round")
      same(#notes, #notes_too, life .. "names that gave way")
      same(save.write((merged(ab, b, last))), text, life .. "merged twice")
      same(save.write((merged(a, ab, last))), text, life .. "merged back")
      same(household.changes(ab), household.changes(a) + household.changes(b) - deeds, life .. "deeds")
      yes(household.knows(ab, a) and household.knows(ab, b), life .. "a deed is missing")
      yes(household.came_from(ab, a) and household.came_from(ab, b), life .. "what a home becomes comes from it")
      same(household.knows(a, b), household.changes(b) == deeds, life .. "knowing the other")
      yes(household.coins(ab) >= 0, life .. "coins owed")
      for _, side in ipairs({ a, b }) do
        local side_pet = only((copy(side)))
        pet.bring(side_pet, last)
        for _, need in ipairs(pet.needs) do yes(only(ab)[need] >= side_pet[need], life .. need .. " got less") end
      end

      -- Through the cloud: one after the other, then everybody once more.
      local cloud = merged(merged(a, b, last), c, last)
      local wanted = save.write(cloud)
      for _, h in ipairs({ a, b, c }) do
        same(save.write((merged(h, cloud, last))), wanted, life .. "through the cloud")
      end
      same(household.changes(cloud), household.changes(a) + household.changes(b) + household.changes(c) - 2 * deeds, life .. "deeds of three")
    end
  end)

  test("a device whose save went back, 60 lives by chance: what it did since counts as another device's", function()
    local short = 0
    for seed = 1, 60 do
      local random = chance(seed * 6007)
      local a, p = begin(seed, "one")
      local now = play_on(a, random, grow(a, p, random, START, seed % 40), 5)
      local older = save.write(a)
      local last = play_on(a, random, now, 1 + seed % 9) -- the cloud knows all of this
      local back, other = save.read(older, "one"), save.read(older, "new")
      for _, h in ipairs({ back, other }) do
        local again = chance(seed * 31 + 5)
        last = math.max(last, play_on(h, again, now, seed % 12))
        if seed % 3 == 0 then household.adopt(h, BO, last, again) end
      end
      local life, unsplit = "life " .. seed .. ": ", save.write(back)
      local had = household.changes((save.read(older)))
      yes(household.came_from(back, save.read(older)), life .. "it doesn't come from its older copy")
      same(household.split(back, save.read(older), "new"), household.changes(back) > had, life .. "whether there was anything to move")
      same(save.write(back), save.write(other), life .. "the save")
      same(back.hand, "new", life .. "the hand")
      household.earn(back, 5)

      local cloud = save.write(a)
      local all, mixed = save.read(save.write(back), "new"), save.read(unsplit, "one")
      household.merge(all, save.read(cloud), last)
      same(household.changes(all), household.changes(a) + household.changes(back) - had, life .. "deeds")
      household.merge(mixed, save.read(cloud), last)
      if household.changes(mixed) < household.changes(all) - 1 then short = short + 1 end
    end
    yes(short > 40, "without the new hand only " .. short .. " lives would lose something, so this shows little")
  end)

  test("a home that didn't become this one is recognized by any count that is higher", function()
    local h = begin(1, "one")
    household.earn(h, 5)
    household.spend(h, 2)
    for what, change in pairs({
      deeds = function(before) before.hands.one.deeds = before.hands.one.deeds + 1 end,
      earned = function(before) before.hands.one.earned = before.hands.one.earned + 1 end,
      spent = function(before) before.hands.one.spent = before.hands.one.spent + 1 end,
      ["another hand"] = function(before) before.hands.two = { deeds = 0, earned = 0, spent = 0 } end,
      meals = function(before) only(before).given.one = { food = 1, fun = 0, rest = 0, clean = 0 } end,
      ["another pet"] = function(before) before.pets.other = only(before) end,
      ["a pet of another kind"] = function(before) only(before).coat = "other" end,
    }) do
      local before = copy(h)
      yes(household.came_from(h, before), "it comes from itself")
      change(before)
      yes(not household.came_from(h, before), "with other " .. what .. " it still comes from there")
    end
  end)

  -- Plain Lua and thrift ------------------------------------------------------------------------

  test("core/ can reach no clock, no chance, no file and no screen", function()
    for _, reach in ipairs({ "os.time()", "math.random()", "io.open('x')", "love.timer.getTime()", "print('x')" }) do
      yes(not pcall(T.load_plain("return " .. reach, "a try")), reach .. " was possible")
    end
    yes(not pcall(T.load_plain("oops = 1", "a try")), "a global was possible")
    same(T.load_plain("return math.floor(1.5)", "a try")(), 1, "what is allowed")
  end)

  test("the same chance gives the same whole number on every device", function()
    -- Checked with whole numbers alone, since broken ones would round here too.
    for _, span in ipairs({ 1, 7, 32, 71, 100, 241, 32401 }) do
      for at = 0, 32767 do
        local number = T.plain.between(function() return at / 32768 end, 5, 4 + span) - 5
        yes(number * 32768 <= at * span and at * span < (number + 1) * 32768,
          "chance " .. at .. " of 32768 gives " .. number .. " of " .. span)
      end
    end
    local function between(number, low, high)
      return T.plain.between(function() return number end, low, high)
    end
    same(between(0, 3, 9), 3, "the lowest")
    same(between(1, 3, 9), 9, "a chance of 1, which a careless device may give")
    same(between(0.5, 0, 2147483646), 1073741823, "half of all there is")
    same(between(0.5, 1, 2000001), 1000001, "half of two million")
  end)

  test("a step makes nothing new in memory", function()
    local _, p, random = begin()
    if jit then jit.off() jit.flush() end -- its machine code counts as memory too
    local second, most = 0, 0
    local function steps(count) -- gives what they made, in KB
      local before = collectgarbage("count")
      for _ = 1, count do
        second = second + 1
        pet.step(p, START + second, random)
        pet.mood(p)
        pet.age(p)
        pet.level(p, "food")
      end
      local made = collectgarbage("count") - before
      most = math.max(most, math.abs(made))
      return made
    end
    steps(1)
    collectgarbage()
    -- Luau's clean-up can't be stopped. So there many short rounds are weighed: steps that made something would
    -- show in nearly every one, and the clean-up's own work only in a few.
    local rounds = pcall(collectgarbage, "stop") and 1 or 100
    steps(1) -- the clean-up gave back room that Lua keeps for calls, and the first step takes it again
    most = 0
    local clean = 0
    for _ = 1, rounds do
      if math.abs(steps(100000 / rounds)) < 0.01 then clean = clean + 1 end
    end
    pcall(collectgarbage, "restart")
    if jit then jit.on() end
    if rounds > 1 then note(string.format("a step makes nothing in %d of %d rounds; at most %.0f KB", clean, rounds, most)) end
    yes(clean > rounds / 2, string.format("steps made something in %d of %d rounds, at most %.2f KB", rounds - clean, rounds, most))
  end)

  test("one pet is small", function()
    local random = chance(5)
    local function weigh(make)
      collectgarbage()
      collectgarbage()
      local before = collectgarbage("count")
      local kept = make()
      collectgarbage()
      collectgarbage()
      return collectgarbage("count") - before, kept
    end
    local h = household.new("one")
    for i = 1, 500 do h.pets[i] = false end -- the list itself is no part of a pet
    local each = weigh(function()
      for i = 1, 500 do
        local p = pet.new(BO, "one", 1, START, random)
        pet.care(p, "feed", "one")
        pet.care(p, "feed", "two")
        h.pets[i] = p
      end
      return h
    end) / 500
    local one, p = begin()
    care_for_all(one, p)
    local size = #save.write(one)
    yes(each > 0.2 and each < 4, "one pet takes " .. each .. " KB")
    note(string.format("one pet that two devices cared for: %.1f KB of memory; a save with one pet: %.1f KB", each, size / 1024))
  end)
end
