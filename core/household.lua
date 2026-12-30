-- One player's pets and coins, on one device or merged from several.
--
-- Each device has a `hand`: a random label that says which device did something, and nothing else.
-- Counts are kept for each hand and only ever grow. So two copies merge by taking the higher count
-- of each hand: nothing is lost, nothing counts twice, and it doesn't matter who merges first.
--
-- When two devices spent the same coins, the debt is forgiven. The same debt can come to light on several
-- devices, and still counts once. Two homes that join later have a debt each, and both count. So `debts`
-- says for which homes one was seen: for "k3v9x2ma", or for "k3v9x2ma+uhqmagzr" once these had joined.
-- A home is called after the hand that did the first deed there.

return function(numbers, plain, pet)
  local household = {}

  household.new_hand = plain.label

  function household.new(hand)
    if hand and not string.find(hand, "^[a-z0-9]+$") then error("a hand is made of a-z and 0-9") end
    return { hand = hand, hands = {}, debts = {}, forgiven = 0, pets = {} }
  end

  local function own(h)
    if not h.hand then error("a copy without a hand is only for merging") end
    local mine = h.hands[h.hand]
    if not mine then
      mine = { deeds = 0, earned = 0, spent = 0 }
      h.hands[h.hand] = mine
      if not next(h.debts) then h.debts[h.hand] = 0 end
    end
    return mine
  end

  local function done(h, coins)
    if not coins then return nil end
    local mine = own(h)
    mine.deeds = plain.add(mine.deeds, 1)
    mine.earned = plain.add(mine.earned, coins)
    return coins
  end

  local function amount(coins)
    if type(coins) ~= "number" or coins < 1 or coins > plain.most or coins ~= math.floor(coins) then
      error("coins have to be a whole number above 0")
    end
    return math.floor(coins)
  end

  -- What a player does. Each gives the coins it earned, or nil when nothing was done.

  function household.adopt(h, about, now, random)
    local p = pet.new(about, h.hand, own(h).deeds + 1, now, random)
    if h.pets[p.id] then error("a pet with this label is here already: `random` repeats itself") end
    h.pets[p.id] = p
    done(h, 0)
    return p
  end

  function household.care(h, p, what)
    own(h)
    return done(h, pet.care(p, what, h.hand))
  end

  function household.clean_up(h, p)
    return done(h, pet.clean_up(p))
  end

  function household.turn_young(h, p)
    return done(h, pet.turn_young(p))
  end

  function household.rename(h, p, name, now)
    return done(h, pet.rename(p, name, h.hand, own(h).deeds + 1, now))
  end

  function household.earn(h, coins)
    return done(h, amount(coins))
  end

  -- true, or nil when there aren't enough coins.
  function household.spend(h, coins)
    coins = amount(coins)
    if coins > household.coins(h) then return nil end
    done(h, 0)
    local mine = own(h)
    mine.spent = plain.add(mine.spent, coins)
    return true
  end

  local function sum(h, what)
    local all = 0
    for _, hand in pairs(h.hands) do all = plain.add(all, hand[what]) end
    return all
  end

  function household.coins(h)
    return plain.add(sum(h, "earned") - sum(h, "spent"), h.forgiven)
  end

  -- Goes up by one with each deed, on any device.
  function household.changes(h)
    return sum(h, "deeds")
  end

  -- Whether everything done in `other` is in `h` already: then there is nothing to send.
  function household.knows(h, other)
    for hand, theirs in pairs(other.hands) do
      local mine = h.hands[hand]
      if not mine or mine.deeds < theirs.deeds then return false end
    end
    return true
  end

  -- Whether `h` can be what became of `before`: whatever is counted for each hand only grows.
  function household.came_from(h, before)
    for hand, had in pairs(before.hands) do
      local now = h.hands[hand]
      if not now or now.deeds < had.deeds or now.earned < had.earned or now.spent < had.spent then return false end
    end
    for id, had in pairs(before.pets) do
      if not h.pets[id] or not pet.came_from(h.pets[id], had) then return false end
    end
    return true
  end

  -- For a device whose save went back to an older one, `before`, while somebody else knows what it did after that.
  -- Under the same hand its new deeds would pass for the forgotten ones, and a merge would count only one of the two.
  -- So all that it did since `before` goes on under a new hand, as if another device had done it. `h` has to come
  -- from `before`. Gives whether there was anything to move.
  function household.split(h, before, hand)
    local old = h.hand
    local mine, had = h.hands[old], before.hands[old] or { deeds = 0, earned = 0, spent = 0 }
    if mine and mine.deeds > had.deeds then
      h.hands[hand] = { deeds = mine.deeds - had.deeds, earned = mine.earned - had.earned, spent = mine.spent - had.spent }
      h.hands[old] = had
      for id, p in pairs(h.pets) do pet.split(p, before.pets[id], old, had.deeds, hand) end
    end
    h.hand = hand
    return h.hands[hand] ~= nil
  end

  -- The most that debts without a home in common add up to: with the one that stands in the way of most others,
  -- or without it.
  local function most(debts)
    local all, worst, ways = 0, nil, 0
    for _, one in ipairs(debts) do
      all = plain.add(all, one.coins)
      local count = 0
      for _, other in ipairs(debts) do if one.meets[other] then count = count + 1 end end
      if count > ways then worst, ways = one, count end
    end
    if not worst then return all end
    local rest, apart = {}, {}
    for _, one in ipairs(debts) do
      if one ~= worst then
        rest[#rest + 1] = one
        if not worst.meets[one] then apart[#apart + 1] = one end
      end
    end
    return math.max(plain.add(worst.coins, most(apart)), most(rest))
  end

  -- Never less than `most`, and quick: of all debts with the same first home only the largest counts, since
  -- `most` can't take two of them either.
  local function at_most(debts)
    local largest, all = {}, 0
    for _, one in ipairs(debts) do
      local first = one.homes[1]
      for _, home in ipairs(one.homes) do if plain.before(home, first) then first = home end end
      largest[first] = math.max(largest[first] or 0, one.coins)
    end
    for _, coins in pairs(largest) do all = plain.add(all, coins) end
    return all
  end

  -- `most` takes longer and longer the more debts hang together. Four homes can't have more than 15. For more
  -- than this many, as in a save made to freeze whoever opens it, `at_most` has to do: a few coins too many,
  -- and never one too few. Debts only get more, so a home never comes back from there and loses coins.
  local TRIED = 16

  -- What is forgiven altogether.
  function household.forgiven(debts)
    local list, living = {}, {} -- `living`: the debts that each home is in
    for group, coins in pairs(debts) do
      if coins > 0 then
        local one = { coins = coins, homes = {}, meets = {} }
        list[#list + 1] = one
        for home in string.gmatch(group, "[^+]+") do
          one.homes[#one.homes + 1] = home
          local there = living[home] or {}
          living[home] = there
          if there[#there] ~= one then there[#there + 1] = one end
        end
      end
    end
    local all, seen = 0, {}
    for _, first in ipairs(list) do
      if not seen[first] then
        seen[first] = true
        local together, homes, at = { first }, {}, 1 -- all debts that hang together with this one
        while together[at] do
          for _, home in ipairs(together[at].homes) do
            if not homes[home] then
              homes[home] = true
              for _, other in ipairs(living[home]) do
                if not seen[other] then
                  seen[other] = true
                  together[#together + 1] = other
                end
              end
            end
          end
          at = at + 1
        end
        if #together > TRIED then
          all = plain.add(all, at_most(together))
        else
          for home in pairs(homes) do
            for _, one in ipairs(living[home]) do
              for _, other in ipairs(living[home]) do if one ~= other then one.meets[other] = true end end
            end
          end
          all = plain.add(all, most(together))
        end
      end
    end
    return all
  end

  local function everyone(debts)
    local homes = {}
    for group in pairs(debts) do
      for home in string.gmatch(group, "[^+]+") do homes[home] = true end
    end
    return table.concat(plain.keys(homes), "+")
  end

  -- Merges `theirs` into `mine`, which stays the same table, so the screen can keep its pets.
  -- `theirs` is used up: read it anew if it is needed again.
  -- Gives a list of names that had to give way, { pet, kept, gave_way }, for the game to tell the player.
  -- Gives nil and a reason when the two can't belong together; then nothing has changed.
  function household.merge(mine, theirs, now)
    for id, p in pairs(mine.pets) do
      local other = theirs.pets[id]
      if other and not pet.same(p, other) then return nil, "not the same pet" end
    end

    local notes = {}
    for _, p in pairs(mine.pets) do pet.bring(p, now) end
    for _, id in ipairs(plain.keys(theirs.pets)) do
      local p, other = mine.pets[id], theirs.pets[id]
      pet.bring(other, now)
      if p then
        local gave_way = pet.join(p, other, mine.hands, theirs.hands)
        if gave_way then notes[#notes + 1] = { pet = id, kept = p.name, gave_way = gave_way } end
      else
        mine.pets[id] = other
      end
    end

    for hand, other in pairs(theirs.hands) do
      local have = mine.hands[hand]
      if have then
        have.deeds = math.max(have.deeds, other.deeds)
        have.earned = math.max(have.earned, other.earned)
        have.spent = math.max(have.spent, other.spent)
      else
        mine.hands[hand] = other
      end
    end

    for group, debt in pairs(theirs.debts) do
      mine.debts[group] = math.max(mine.debts[group] or 0, debt)
    end
    mine.forgiven = household.forgiven(mine.debts)
    -- Two devices may have spent the same coins. Both things stay bought, and the debt is forgiven.
    local debt = sum(mine, "spent") - sum(mine, "earned")
    if debt > mine.forgiven then
      mine.debts[everyone(mine.debts)] = debt
      mine.forgiven = household.forgiven(mine.debts) -- as whoever opens the save will find it
    end
    return notes
  end

  return household
end
