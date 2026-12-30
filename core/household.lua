-- One player's pets and coins, on one device or merged from several.
--
-- Each device has a `hand`: a random label that says which device did something, and nothing else.
-- Counts are kept for each hand and only ever grow. So two copies merge by taking the higher count
-- of each hand: nothing is lost, nothing counts twice, and it doesn't matter who merges first.

return function(numbers, plain, pet)
  local household = {}

  household.new_hand = plain.label

  function household.new(hand)
    if hand and not string.find(hand, "^[a-z0-9]+$") then error("a hand is made of a-z and 0-9") end
    return { hand = hand, hands = {}, forgiven = 0, pets = {} }
  end

  local function own(h)
    if not h.hand then error("a copy without a hand is only for merging") end
    local mine = h.hands[h.hand]
    if not mine then
      mine = { deeds = 0, earned = 0, spent = 0 }
      h.hands[h.hand] = mine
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

    -- Two devices may have spent the same coins. Both things stay bought, and the debt is forgiven.
    local debt = sum(mine, "spent") - sum(mine, "earned")
    mine.forgiven = math.max(mine.forgiven, theirs.forgiven, debt)
    return notes
  end

  return household
end
