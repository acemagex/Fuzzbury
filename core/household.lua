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

  local function meet(one, other)
    for home in string.gmatch(one, "[^+]+") do
      if string.find("+" .. other .. "+", "+" .. home .. "+", 1, true) then return true end
    end
    return false
  end

  -- The most that debts without a home in common add up to: `groups` lists whose debts to look at.
  local function most(debts, groups)
    local first = groups[1]
    if not first then return 0 end
    local rest, apart = {}, {}
    for i = 2, #groups do
      rest[#rest + 1] = groups[i]
      if not meet(first, groups[i]) then apart[#apart + 1] = groups[i] end
    end
    local with = plain.add(debts[first], most(debts, apart))
    if #apart == #rest then return with end
    return math.max(with, most(debts, rest))
  end

  -- What is forgiven altogether.
  function household.forgiven(debts)
    local groups = {}
    for _, group in ipairs(plain.keys(debts)) do
      if debts[group] > 0 then groups[#groups + 1] = group end
    end
    return most(debts, groups)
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
      mine.forgiven = debt
    end
    return notes
  end

  return household
end
