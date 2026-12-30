-- Keeps the home on this device's disk, so that nothing that goes wrong while writing can lose it.
--
--   home-a.txt, home-b.txt   written in turn, so the newest good copy is never written over
--   home-day.txt             one from an earlier day, in case both are gone
--   home-broken.txt          the copies that couldn't be read last, to look into
--   hand.txt                 this device's own label. A backup must not carry it to another device
--
-- A copy is a line "copy <number> <when>", and below it what core/ made of the home.
-- `disk` is handed in: read(name) gives a text or nil; write(name, text) gives true, or nil and why.

local SLOTS = { "home-a.txt", "home-b.txt" }
local DAY, BROKEN, HAND = "home-day.txt", "home-broken.txt", "hand.txt"
local A_DAY = 24 * 60 * 60
local CLOCK_IS_SET = 363 * A_DAY -- there was no game before 30 December 2026: such a clock was never set

return function(core, disk, random)
  local saving = {}
  local number, slot = 0, 1 -- of the newest copy, and where the next one goes
  local locked = false -- a newer game's save is here: write nothing
  local on_disk -- the home's text as it was last read or written
  local hand, hand_on_disk

  local function look(name)
    local text = disk.read(name)
    if not text then return nil end
    local count, when, body = string.match(text, "^copy (%d+) (%d+)\n(.*)$")
    local copy = { text = text, number = tonumber(count) or 0, when = tonumber(when) or 0, body = body }
    copy.home, copy.why, copy.details = core.save.read(body)
    return copy
  end

  -- Whether another window of the game has saved since.
  function saving.moved()
    for _, name in ipairs(SLOTS) do
      local copy = look(name)
      if copy and (copy.why == "newer" or copy.home and copy.number > number) then return true end
    end
    return false
  end

  -- Gives true once the home is on the disk; else nil and why:
  --   "newer"  the save belongs to a newer game
  --   "moved"  another window has saved since: open it again, or its deeds get lost
  function saving.write(home, now)
    if locked then return nil, "newer" end
    if saving.moved() then return nil, "moved" end
    if not hand_on_disk then hand_on_disk = disk.write(HAND, hand) end
    local body = core.save.write(home)
    local text = string.format("copy %.0f %.0f\n", number + 1, math.max(0, now)) .. body
    local fine, why = disk.write(SLOTS[slot], text)
    if fine and disk.read(SLOTS[slot]) ~= text then fine, why = nil, "it reads back differently" end
    if not fine then return nil, tostring(why) end -- the copy before is still good, and stays
    number, slot, on_disk = number + 1, 3 - slot, body
    return true
  end

  -- Opens the newest copy that can be read. Gives the home and what happened:
  --   "new"    there was none
  --   "fine"   as it was left
  --   "older"  the newest one was damaged or gone, and this is the one before
  --   "lost"   no copy could be read: a new home, and the broken copies are kept
  --   "newer"  a newer game saved it: no home, and nothing gets written
  -- The third value is for a log.
  function saving.open(now)
    local found = { [SLOTS[1]] = look(SLOTS[1]), [SLOTS[2]] = look(SLOTS[2]), [DAY] = look(DAY) }
    local best, from
    local broken, details = {}, {}
    for _, name in ipairs({ SLOTS[1], SLOTS[2], DAY }) do
      local copy = found[name]
      if copy and copy.why == "newer" then
        locked = true
        return nil, "newer", copy.details
      elseif copy and copy.why then
        broken[#broken + 1] = copy.text
        details[#details + 1] = name .. ": " .. tostring(copy.details)
      elseif copy and (not best or copy.number > best.number) then
        best, from = copy, name
      end
    end
    if #broken > 0 then disk.write(BROKEN, table.concat(broken, "\n\n")) end

    hand = disk.read(HAND)
    if hand and not string.find(hand, "^[a-z0-9]+$") then hand = nil end

    -- One of the two, broken or missing, may have been the newest. Only a home that was saved
    -- a single time has one copy.
    local a, b = found[SLOTS[1]], found[SLOTS[2]]
    local state
    if not best then
      state = (#broken > 0 or hand) and "lost" or "new"
    elseif a and a.home and (b and b.home or not b and a.number == 1) then
      state = "fine"
    else
      state = "older"
    end

    -- What an older copy has forgotten may be known elsewhere under this device's label,
    -- so its deeds go on under a new one. It is written with the first save.
    hand_on_disk = hand ~= nil and state == "fine"
    if not hand_on_disk then hand = core.household.new_hand(random) end

    locked = false
    number = best and best.number or 0
    slot = from == SLOTS[1] and 2 or 1
    on_disk = best and best.body
    local home = best and core.save.read(best.body, hand) or core.household.new(hand)

    if state == "fine" then
      local day = found[DAY]
      if not day or day.why or math.abs(best.when - day.when) >= A_DAY then disk.write(DAY, best.text) end
    elseif state ~= "new" then -- make both copies whole again; the first write goes over the bad one
      for _ = 1, 2 do saving.write(home, now) end
    end
    return home, state, table.concat(details, "; ")
  end

  -- What may be sent to the cloud, once there is one: only what is on the disk already, and only
  -- from a device that knows what time it is. Else nil.
  function saving.sendable(now)
    if now >= CLOCK_IS_SET then return on_disk end
  end

  return saving
end
