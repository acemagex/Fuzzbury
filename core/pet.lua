-- The life of one pet. It knows no clock, no chance and no screen: `now` and `random` are handed in.
-- A player's deeds go through household.lua, which counts them and pays the coins.
--
-- A need is the number of seconds left until it would be empty, so it sinks by one a second,
-- and one big step gives the same as many small ones.

return function(numbers, plain)
  local pet = {}

  local names, moods, full, floor = {}, {}, {}, {}
  for i, need in ipairs(numbers.needs) do
    names[i] = need.name
    moods[i] = need.mood
    full[need.name] = need.lasts
    floor[need.name] = plain.share(need.lasts, numbers.floor)
  end
  pet.needs = names

  -- The one place that looks at the time. A clock set backwards costs nothing and stops nothing:
  -- no time has passed, and the pet's life goes on from the new time.
  local function reading(now)
    now = math.floor(now)
    if not (now > 0) then return 0 end -- also a clock that was never set, or gives no number
    if now > plain.most then return plain.most end
    return now
  end

  local function elapsed(p, now)
    now = reading(now)
    local seconds = now - p.seen
    p.seen = now
    if seconds < 0 then return 0 end
    return seconds
  end

  local function pass(p, seconds)
    for i = 1, #names do
      local name = names[i]
      local left = p[name] - seconds
      if left < floor[name] then left = floor[name] end
      p[name] = left
    end
    local together = seconds
    if together > p.company then together = p.company end
    p.grown = p.grown + together
    p.company = p.company - together
  end

  -- `about` holds species, coat, name and personality. `hand` and `deed`: see household.lua.
  function pet.new(about, hand, deed, now, random)
    for _, what in ipairs({ "species", "coat", "personality", "name" }) do
      if type(about[what]) ~= "string" then error("a pet needs a text for: " .. what) end
    end
    local p = {
      id = plain.label(random),
      species = about.species,
      coat = about.coat,
      personality = about.personality,
      name = about.name,
      named = reading(now), named_by = hand, named_deed = deed,
      grown = 0, lives = 1, company = numbers.age.company,
      poops = 0, poop_in = plain.between(random, numbers.poop.shortest, numbers.poop.longest),
      seen = reading(now),
      given = {}, -- what each hand has added to each need, ever
      pause = 0, moment = nil, -- idling; not saved
    }
    for i = 1, #names do p[names[i]] = plain.share(full[names[i]], numbers.start) end
    return p
  end

  local function new_pause(p, random)
    local idle = numbers.idle
    local kind = numbers.personalities[p.personality] or numbers.personalities[numbers.personality]
    local seconds
    if plain.between(random, 1, 100) <= idle.long_chance then
      seconds = plain.between(random, idle.long_shortest, idle.long_longest)
    else
      seconds = plain.between(random, idle.shortest, idle.longest)
    end
    return plain.share(seconds, kind.pause)
  end

  local function new_moment(p, random)
    local idle = numbers.idle
    local kind = numbers.personalities[p.personality] or numbers.personalities[numbers.personality]
    if kind.loves ~= p.moment and plain.between(random, 1, 100) <= idle.loved_chance then return kind.loves end
    local at = plain.between(random, 1, #idle.moments)
    if idle.moments[at] == p.moment then at = at % #idle.moments + 1 end -- never twice in a row
    return idle.moments[at]
  end

  -- Lets time go by. Call it as often as you like. Gives the idle moment that starts now, or nil.
  function pet.step(p, now, random)
    local seconds = elapsed(p, now)
    if seconds == 0 then return nil end
    pass(p, seconds)

    local poop, left = numbers.poop, seconds
    while p.poops < poop.most and left >= p.poop_in do
      left = left - p.poop_in
      p.poops = p.poops + 1
      p.poop_in = plain.between(random, poop.shortest, poop.longest)
    end
    if p.poops < poop.most then p.poop_in = p.poop_in - left end

    p.pause = p.pause - seconds
    if p.pause > 0 then return nil end
    p.pause = new_pause(p, random)
    p.moment = new_moment(p, random)
    return p.moment
  end

  -- How full a need is, from 0 to 1.
  function pet.level(p, need)
    return p[need] / full[need]
  end

  function pet.mood(p)
    local mood = numbers.mood
    local low, lowest, worst = 0, 101, 1
    for i = 1, #names do
      local share = p[names[i]] * 100 / full[names[i]]
      if share < mood.low then low = low + 1 end
      if share < lowest then lowest, worst = share, i end
    end
    if low >= mood.grumpy then return "grumpy" end
    if low > 0 then return moods[worst] end
    if lowest >= mood.happy then return "happy" end
    return "content"
  end

  function pet.age(p)
    if p.grown < numbers.age.adult then return "baby" end
    if p.grown < numbers.age.elder then return "adult" end
    return "elder"
  end

  function pet.can_turn_young(p)
    return p.grown >= numbers.age.elder + numbers.age.young_again
  end

  -- The four deeds. Each gives nil when nothing was done.

  -- Gives the coins earned; 0 is a deed too.
  function pet.care(p, what, hand)
    local care = numbers.cares[what]
    if not care then error("no such care: " .. tostring(what)) end
    local need = care.need
    local before, top = p[need], full[need]
    if not care.always and before >= plain.share(top, numbers.enough) then return nil end
    local after = before + plain.share(top, care.gives)
    if after > top then after = top end
    p[need] = after
    local mine = p.given[hand]
    if not mine then
      mine = {}
      for i = 1, #names do mine[names[i]] = 0 end
      p.given[hand] = mine
    end
    mine[need] = plain.add(mine[need], after - before)
    p.company = numbers.age.company
    if before < plain.share(top, numbers.wanted) then return care.coins end
    return 0
  end

  function pet.clean_up(p)
    if p.poops == 0 then return nil end
    p.poops = p.poops - 1
    p.company = numbers.age.company
    return numbers.poop.coins
  end

  function pet.turn_young(p)
    if not pet.can_turn_young(p) then return nil end
    p.lives = p.lives + 1
    p.grown = 0
    p.company = numbers.age.company
    return 0
  end

  function pet.rename(p, name, hand, deed, now)
    if type(name) ~= "string" then error("a name has to be a text") end
    if name == p.name then return nil end
    local stamp = reading(now)
    if stamp <= p.named then stamp = plain.add(p.named, 1) end -- newer, whatever the clock says
    p.name, p.named, p.named_by, p.named_deed = name, stamp, hand, deed
    return 0
  end

  -- Merging. Two copies of one pet, first brought to the same moment.

  -- Like a step, but without chance, so that both sides of a merge get the same.
  -- A poop that is due comes with the next step.
  function pet.bring(p, now)
    local seconds = elapsed(p, now)
    pass(p, seconds)
    if p.poops < numbers.poop.most then p.poop_in = math.max(0, p.poop_in - seconds) end
  end

  function pet.same(a, b)
    return a.id == b.id and a.species == b.species and a.coat == b.coat and a.personality == b.personality
  end

  -- What `other` was given that `p` hasn't had.
  local function missing(p, other, need)
    local sum = 0
    for hand, given in pairs(other.given) do
      local have = p.given[hand]
      local more = given[need] - (have and have[need] or 0)
      if more > 0 then sum = plain.add(sum, more) end
    end
    return sum
  end

  local function named_later(a, b)
    if a.named ~= b.named then return a.named > b.named end
    if a.name ~= b.name then return plain.before(b.name, a.name) end
    if a.named_by ~= b.named_by then return plain.before(b.named_by, a.named_by) end
    return a.named_deed >= b.named_deed
  end

  -- `a` becomes the merged pet; `b` stays as it is. `a_hands` and `b_hands` are what each side
  -- knows of (household.lua). Gives the name that had to give way, if the two didn't know of each other.
  function pet.join(a, b, a_hands, b_hands)
    -- What one side was given is added to the other. The smaller sum counts, since a meal that
    -- was digested long ago fills nobody; and never less than either side shows.
    for i = 1, #names do
      local need = names[i]
      local both = math.min(plain.add(a[need], missing(a, b, need)), plain.add(b[need], missing(b, a, need)))
      a[need] = math.min(full[need], math.max(a[need], b[need], both))
    end
    for hand, given in pairs(b.given) do
      local mine = a.given[hand]
      if not mine then
        mine = {}
        a.given[hand] = mine
      end
      for i = 1, #names do mine[names[i]] = math.max(mine[names[i]] or 0, given[names[i]]) end
    end

    a.poops = math.min(a.poops, b.poops) -- what was cleaned up stays clean
    a.poop_in = math.max(a.poop_in, b.poop_in)
    a.company = math.max(a.company, b.company)

    if a.lives == b.lives then
      a.grown = math.max(a.grown, b.grown)
    elseif b.lives > a.lives then -- turned young again over there
      a.lives, a.grown = b.lives, b.grown
    end

    local gave_way
    local winner, loser, winner_hands = a, b, a_hands
    if not named_later(a, b) then winner, loser, winner_hands = b, a, b_hands end
    if winner.name ~= loser.name then
      local known = winner_hands[loser.named_by]
      if not known or known.deeds < loser.named_deed then gave_way = loser.name end
    end
    a.name, a.named, a.named_by, a.named_deed = winner.name, winner.named, winner.named_by, winner.named_deed
    return gave_way
  end

  -- See household.came_from.
  function pet.came_from(p, before)
    for hand, had in pairs(before.given) do
      for i = 1, #names do
        local need = names[i]
        if had[need] > (p.given[hand] and p.given[hand][need] or 0) then return false end
      end
    end
    return pet.same(p, before)
  end

  -- What `old` did since `before`, an older copy of this pet or nil, was done by `hand`. `deeds`: what `old` had
  -- done by then. See household.split.
  function pet.split(p, before, old, deeds, hand)
    local given, since = p.given[old], {}
    if given then
      for i = 1, #names do
        local need = names[i]
        local had = before and before.given[old] and before.given[old][need] or 0
        since[need], given[need] = given[need] - had, had
      end
      p.given[hand] = since
    end
    if p.named_by == old and p.named_deed > deeds then p.named_by, p.named_deed = hand, p.named_deed - deeds end
  end

  -- After loading: a version with other numbers may have saved it.
  function pet.fit(p)
    for i = 1, #names do
      local need = names[i]
      p[need] = math.max(floor[need], math.min(full[need], p[need]))
    end
    p.poops = math.min(p.poops, numbers.poop.most)
    p.poop_in = math.min(p.poop_in, numbers.poop.longest)
    p.company = math.min(p.company, numbers.age.company)
  end

  return pet
end
