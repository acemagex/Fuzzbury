-- Keeps the home on this device's disk, so that nothing that goes wrong while writing can lose it.
--
--   home-a.txt, home-b.txt   written in turn, so the newest good copy is never written over
--   home-day.txt             one that is renewed once a day, in case both are gone
--   home-broken.txt          copies that couldn't be read, to look into. One with a home in it is never
--                            written over: the next lost home goes to home-broken-2.txt
--   hand.txt                 this device's own label. A backup must not carry it to another device
--
-- A copy is a line "copy <number> <when> <check>", and below it what core/ made of the home.
-- `disk` is handed in: read(name) gives a text or nil; write(name, text) gives true, or nil and why.

local SLOTS = { "home-a.txt", "home-b.txt" }
local DAY, HAND = "home-day.txt", "hand.txt"
local A_DAY = 24 * 60 * 60
local CLOCK_IS_SET = 363 * A_DAY -- there was no game before 30 December 2026: such a clock was never set

return function(core, disk, random)
  local saving = {}
  local number, slot = 0, 1 -- of the newest copy, and where the next one goes
  local newest, body_of_it -- its whole text, and the home in it
  local tried = {} -- the texts of the writes that failed since then; one may have arrived all the same
  local day -- when the copy in home-day.txt was made
  local locked -- "newer" or "unknown": a save lies here that isn't ours to change, so write nothing
  local lost -- broken copies that may be all that is left of a home: { text, name }
  local hand, hand_on_disk

  -- One wrong digit here would pass an older copy off as the newest, so the line has a check of its own.
  local function first_line(count, when)
    return string.format("copy %.0f %.0f %.0f\n", count, when, (count * 31 + when) % 9973)
  end

  -- A copy of the disk: its home, or `why` there is none: "damaged", "newer" or "unknown", see core/save.lua.
  -- `sure` when its first line is right. Without that nobody knows how old it is.
  local function look(name)
    local text = disk.read(name)
    if not text then return nil end
    local first, body = string.match(text, "^(copy [^\n]*\n)(.*)$")
    local count, when = string.match(first or "", "^copy (%d+) (%d+) ")
    count, when = tonumber(count), tonumber(when)
    local copy = { text = text, body = body or "", number = 0, when = 0 }
    if count and first == first_line(count, when) then copy.sure, copy.number, copy.when = true, count, when end
    copy.home, copy.why, copy.details = core.save.read(copy.body)
    return copy
  end

  -- Whether a copy isn't ours to write over. One that we can't make sense of is no loss once there is a newer
  -- one that we can.
  local function foreign(copy, than)
    return copy.why == "newer" or copy.why == "unknown" and (not than or copy.number > than)
  end

  -- Whether another window of the game has saved since.
  function saving.moved()
    for _, name in ipairs(SLOTS) do
      local copy = look(name)
      if copy and (foreign(copy, number) or copy.home and copy.sure and copy.number >= number
        and copy.text ~= newest and not tried[copy.text]) then return true end
    end
    return false
  end

  -- Writes, and believes only what it can read back.
  local function put(name, text)
    local fine, why = disk.write(name, text)
    if not fine then return nil, tostring(why) end
    if disk.read(name) ~= text then return nil, "it reads back differently" end
    return true
  end

  local function renew_day(text, when)
    if (not day or math.abs(when - day) >= A_DAY) and put(DAY, text) then day = when end
  end

  -- Keeps broken copies in the first file that has no other home in it.
  local function place_for(text)
    local n, name, there = 1, "home-broken.txt", nil
    while true do
      there = disk.read(name)
      if not there or there == text or not string.find(there, "\npet ", 1, true) then return name end
      n = n + 1
      name = "home-broken-" .. n .. ".txt"
    end
  end
  local function keep_lost()
    if not lost then return true end
    if disk.read(lost.name) ~= lost.text then
      local fine, why = put(lost.name, lost.text)
      if not fine then return nil, why end
    end
    lost = nil
    return true
  end

  -- Gives true once the home is on the disk; else nil and why:
  --   "newer", "unknown"   the save isn't ours to change
  --   "moved"              another window has saved since: open it again, or its deeds get lost
  function saving.write(home, now)
    if locked then return nil, locked end
    if saving.moved() then return nil, "moved" end
    local body = core.save.write(home)
    local readable, _, details = core.save.read(body)
    if not readable then return nil, "it could not be read again: " .. tostring(details) end
    local kept, why_not = keep_lost()
    if not kept then return nil, why_not end
    if not hand_on_disk then -- without it the next start would go on under the old one
      local fine, why = put(HAND, hand)
      if not fine then return nil, why end
      hand_on_disk = true
    end

    local when = math.floor(math.max(0, now))
    local text = first_line(number + 1, when) .. body
    local fine, why = put(SLOTS[slot], text)
    if not fine then -- the copy before is still good, and stays; the next try goes to the same place
      tried[text] = true
      return nil, why
    end
    number, slot = number + 1, 3 - slot
    newest, body_of_it, tried = text, body, {}
    renew_day(text, when) -- here too: a Raspberry Pi may run for months
    return true
  end

  -- Opens the newest copy that can be read. Gives the home and what happened:
  --   "new"      there was none
  --   "fine"     as it was left
  --   "older"    the newest one was damaged or gone, and this is the one before
  --   "lost"     no copy with a pet could be read: a new home, and the broken copies are kept
  --   "newer", "unknown"   the save isn't ours to change: no home, and nothing gets written
  -- The third value is for a log.
  function saving.open(now)
    number, slot, newest, body_of_it, tried, locked, lost = 0, 1, nil, nil, {}, nil, nil
    local found, best, from = {}, nil, nil
    local broken, details = {}, {}
    for _, name in ipairs({ SLOTS[1], SLOTS[2], DAY }) do
      local copy = look(name)
      found[name] = copy
      if copy and copy.home and (not best or copy.number > best.number) then best, from = copy, name end
      if copy and (copy.why == "damaged" or not copy.sure) then
        broken[#broken + 1] = copy.text
        details[#details + 1] = name .. ": " .. tostring(copy.details or "the first line is wrong")
      end
    end
    for _, name in ipairs({ SLOTS[1], SLOTS[2], DAY }) do
      local copy = found[name]
      if copy and foreign(copy, best and best.number) then
        locked = copy.why
        return nil, locked, copy.details
      end
    end

    local without -- a pet is in the broken copies, and not in the one that is opened
    if #broken > 0 then
      local text = table.concat(broken, "\n\n")
      for id in string.gmatch(text, "\npet ([^ \n]+) ") do
        without = without or not (best and best.home.pets[id])
      end
      if (from == SLOTS[1] or from == SLOTS[2]) and not without then -- at most one deed is gone with it
        if place_for(text) == "home-broken.txt" then put("home-broken.txt", text) end
      else
        lost = { text = text, name = place_for(text) }
        keep_lost() -- if there is no room now, it is tried again before each write
      end
    end

    hand = disk.read(HAND)
    if hand and not string.find(hand, "^[a-z0-9]+$") then hand = nil end

    -- One of the two, broken or missing, may have been the newest. Only a home that was saved
    -- a single time has one copy.
    local function whole(copy) return copy and copy.sure and copy.why ~= "damaged" end
    local a, b = found[SLOTS[1]], found[SLOTS[2]]
    local state
    if not best then
      state = (#broken > 0 or hand) and "lost" or "new"
    elseif whole(a) and (whole(b) or not b and a.number == 1) then
      state = "fine"
    elseif without and not next(best.home.pets) then
      state = "lost" -- the opened one is from after an earlier loss, before the adoption
    else
      state = "older"
    end

    -- What an older copy has forgotten may be known elsewhere under this device's label,
    -- so its deeds go on under a new one. It is written with the first save.
    hand_on_disk = hand ~= nil and state == "fine"
    if not hand_on_disk then hand = core.household.new_hand(random) end

    if best then
      number, newest, body_of_it = best.number, best.text, best.body
      slot = from == SLOTS[1] and 2 or 1
    end
    day = whole(found[DAY]) and found[DAY].home and found[DAY].when or nil
    local home = best and core.save.read(best.body, hand) or core.household.new(hand)

    if state == "fine" then
      renew_day(best.text, best.when)
    elseif state ~= "new" then -- make both copies whole again; the first write goes over the bad one
      for _ = 1, 2 do saving.write(home, now) end
    end
    return home, state, table.concat(details, "; ")
  end

  -- What may be sent to the cloud, once there is one: only what is on the disk already, and only
  -- from a device that knows what time it is. Else nil.
  function saving.sendable(now)
    if now >= CLOCK_IS_SET then return body_of_it end
  end

  return saving
end
