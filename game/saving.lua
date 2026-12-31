-- Keeps the home on this device's disk, so that nothing that goes wrong while writing can lose it.
--
--   home-a.txt, home-b.txt   written in turn, so the newest good copy is never written over
--   home-day.txt             one that is renewed once a day, in case both are gone
--   home-broken.txt          copies that couldn't be read, to look into. One with a home in it is never
--                            written over: the next lost home goes to home-broken-2.txt
--   hand.txt                 this device's own label. A backup must not carry it to another device
--   cloud.txt                how many deeds under that label may be in the cloud, and the home from before anybody
--                            else could have done some. It stays on this device too
--
-- A copy is a line "copy <number> <when> <check>", and below it what core/ made of the home.
-- `disk` is the platform's (game/platform.lua).

local SLOTS = { "home-a.txt", "home-b.txt" }
local DAY, HAND, CLOUD = "home-day.txt", "hand.txt", "cloud.txt"
local A_DAY = 24 * 60 * 60
local CLOCK_IS_SET = 363 * A_DAY -- there was no game before 30 December 2026: such a clock was never set

return function(core, disk, random)
  local saving, digits = {}, core.plain.digits
  local number, slot = 0, 1 -- of the newest copy, and where the next one goes
  local newest, body_of_it -- its whole text, and the home in it
  local tried = {} -- the texts of the writes that failed since then; one may have arrived all the same
  local day -- when the copy in home-day.txt was made
  local locked -- "newer", "unknown" or "unread": a save lies here that isn't ours to change, so write nothing
  local lost -- broken copies that may be all that is left of a home: { text, name }
  local hand, hand_on_disk
  local home_first -- the hand goes onto the disk after the home, not before it

  -- See "The cloud" below.
  local sent, note -- how many deeds under our hand may be in the cloud; the text of cloud.txt as we know it
  local start -- the home as it was when the cloud last had all that was done under our hand, or when the hand was new
  local asked, base -- whether the cloud was asked since the home was opened; the number of its save that is in ours
  local given -- what `sendable` gave last, until the cloud has answered or is asked again

  -- One wrong digit here would pass an older copy off as the newest, so the line has a check of its own.
  local function first_line(count, when)
    return "copy " .. digits(count) .. " " .. digits(when) .. " " .. digits((count * 31 + when) % 9973) .. "\n"
  end

  -- A copy of the disk: its home, or `why` there is none: "damaged", "newer" or "unknown", see core/save.lua.
  -- `sure` when its first line is right. Without that nobody knows how old it is.
  -- Nil when there is none; nil and why when it couldn't be read.
  local function look(name)
    local text, why = disk.read(name)
    if not text then return nil, why end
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

  -- Whether another window of the game has saved since. A copy that can't be read doesn't stop the saving: the next one
  -- that goes to its place makes it whole.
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
    local there, why_not = disk.read(name)
    if there ~= text then return nil, why_not or "it reads back differently" end
    return true
  end

  local function own_deeds(home)
    local mine = home and home.hands[hand]
    return mine and mine.deeds or 0
  end

  -- cloud.txt is "sent <hand> <deeds>", and below it `start`. A folder can come back from a backup or get a twin on
  -- another PC without anybody noticing, and the game can be opened many times before it gets to the cloud. So each
  -- time it takes `start` from there.
  local function look_at_note()
    note = disk.read(CLOUD)
    local whose, deeds, below = string.match(note or "", "^sent ([a-z0-9]+) (%d+)\n(.*)$")
    if whose == hand then return tonumber(deeds), below end
  end
  -- Without a note that fits the home we start from here, and nothing was sent as far as we know. At worst that costs
  -- a new hand. It doesn't fit when only the save came back, or only the note.
  local function read_note(home, body)
    sent, start = 0, body
    local deeds, below = look_at_note()
    local before = deeds and deeds <= own_deeds(home) and core.save.read(below)
    if before and core.household.came_from(home, before) then sent, start = deeds, below end
  end
  -- Another window may have sent something since.
  local function hear()
    if disk.read(CLOUD) ~= note then sent = math.max(sent, look_at_note() or 0) end
  end
  local function keep_note() -- only once the hand is on the disk
    hear()
    local text = "sent " .. hand .. " " .. digits(sent) .. "\n" .. start
    if text == note then return true end
    local fine, why = put(CLOUD, text)
    if fine then note = text end -- else the old one still counts as known, or it would pass for another window's
    return fine, why
  end

  local function renew_day(text, when)
    if (not day or math.abs(when - day) >= A_DAY) and put(DAY, text) then day = when end
  end

  -- Keeps broken copies in the first file that has no other home in it. One that can't be read may have one. No name when
  -- nothing at all can be read.
  local function place_for(text)
    for n = 1, 99 do
      local name = n == 1 and "home-broken.txt" or "home-broken-" .. n .. ".txt"
      local there, why = disk.read(name)
      if not why and (not there or there == text or not string.find(there, "\npet ", 1, true)) then return name end
    end
  end
  local function keep_lost()
    if not lost then return true end
    lost.name = lost.name or place_for(lost.text)
    if not lost.name then return nil, "there is no place for the home that was lost" end
    if disk.read(lost.name) ~= lost.text then
      local fine, why = put(lost.name, lost.text)
      if not fine then return nil, why end
    end
    lost = nil
    return true
  end

  local function keep_hand()
    if hand_on_disk then return true end -- without it the next start would go on under the old one
    local fine, why = put(HAND, hand)
    hand_on_disk = fine
    return fine, why
  end

  -- Gives true once the home is on the disk; else nil and why:
  --   "newer", "unknown", "unread"   the save isn't ours to change
  --   "moved"              another window has saved since: open it again, or its deeds get lost
  function saving.write(home, now)
    if locked then return nil, locked end
    if saving.moved() then return nil, "moved" end
    local body = core.save.write(home)
    local readable, _, details = core.save.read(body)
    if not readable then return nil, "it could not be read again: " .. tostring(details) end
    local kept, why_not = keep_lost()
    if not kept then return nil, why_not end
    if not home_first then
      local fine, why = keep_hand()
      if not fine then return nil, why end
      keep_note() -- if there is no room for it, the home is saved all the same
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
    if home_first then
      home_first = false
      return keep_hand()
    end
    return true
  end

  -- What was done since `start` goes on under a new hand. If the game ends between the two writes, the old hand
  -- finds the same again. The other way round the new hand would stand beside a home where nothing has been split.
  local function split(home)
    hand, hand_on_disk, sent = core.household.new_hand(random), false, 0
    home_first = core.household.split(home, core.save.read(start) or core.household.new(hand), hand)
    start = core.save.write(home)
  end

  -- Opens the newest copy that can be read. Gives the home and what happened:
  --   "new"      there was none
  --   "fine"     as it was left
  --   "older"    the newest one was damaged or gone, or couldn't be read, and this is the one before
  --   "lost"     no copy with a pet could be read: a new home, and the broken copies are kept
  --   "newer", "unknown"   the save isn't ours to change: no home, and nothing gets written
  --   "unread"   the disk doesn't give it now, and may the next time: no home, and nothing gets written
  -- The third value is for a log.
  function saving.open(now)
    number, slot, newest, body_of_it, tried, locked, lost = 0, 1, nil, nil, {}, nil, nil
    home_first, sent, note, start, asked, base, given = false, 0, nil, nil, false, nil, nil
    local found, best, from = {}, nil, nil
    local broken, details, unread = {}, {}, {}
    for _, name in ipairs({ SLOTS[1], SLOTS[2], DAY }) do
      local copy, why = look(name)
      found[name], unread[name] = copy, why
      if why then details[#details + 1] = name .. " can't be read: " .. why end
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

    hand, unread[HAND] = disk.read(HAND)
    if unread[HAND] then details[#details + 1] = HAND .. " can't be read: " .. unread[HAND] end
    if hand and not string.find(hand, "^[a-z0-9]+$") then hand = nil end

    -- What can't be read now may be whole the next time, and what is opened instead would soon be written over it. So one
    -- of the two newest copies has to be there, where at most one deed is missing, and that isn't the adoption.
    local hidden = unread[SLOTS[1]] or unread[SLOTS[2]]
    local function will_do(copy) return copy and copy.home and (not hidden or next(copy.home.pets)) end
    if next(unread) and not will_do(found[SLOTS[1]]) and not will_do(found[SLOTS[2]]) then
      locked = "unread"
      return nil, locked, table.concat(details, "; ")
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
        lost = { text = text }
        keep_lost() -- if there is no room now, it is tried again before each write
      end
    end

    -- One of the two, broken or missing, may have been the newest. Only a home that was saved
    -- a single time has one copy.
    local function whole(copy) return copy and copy.sure and copy.why ~= "damaged" end
    local a, b = found[SLOTS[1]], found[SLOTS[2]]
    local state
    if not best then
      state = (#broken > 0 or hand) and "lost" or "new"
    elseif whole(a) and (whole(b) or not b and not hidden and a.number == 1) then
      state = "fine"
    elseif without and not next(best.home.pets) then
      state = "lost" -- the opened one is from after an earlier loss, before the adoption
    else
      state = "older"
    end

    local home
    if hand and best then
      home = core.save.read(best.body, hand)
      read_note(home, best.body)
    end
    hand_on_disk = hand ~= nil and state == "fine"
    if not hand_on_disk then
      -- What an older copy has forgotten may be known elsewhere under this device's label, so its deeds go on under
      -- a new one, together with those since `start`. It is written with the first save.
      if home then split(home)
      else
        hand = core.household.new_hand(random)
        home = best and core.save.read(best.body, hand) or core.household.new(hand)
        start = core.save.write(home)
      end
    end

    if best then
      number, newest, body_of_it = best.number, best.text, best.body
      slot = from == SLOTS[1] and 2 or 1
    end
    day = whole(found[DAY]) and found[DAY].home and found[DAY].when or nil

    if state == "fine" then
      renew_day(best.text, best.when)
    elseif state ~= "new" and not hidden then -- make both copies whole again; the first write goes over the bad one
      for _ = 1, 2 do saving.write(home, now) end
    end
    return home, state, table.concat(details, "; ")
  end

  -- ---- The cloud, once there is one ----
  --
  -- It keeps the last save and gives it a number. A device asks for that one whenever it has opened its home,
  -- and tells `arrived`. Then it sends what `sendable` gives, with the number that is in there. If the cloud
  -- has another number by now, it stores nothing and answers with its newest save, which goes to `arrived` again.
  --
  -- A save can go back to an older one, as when a whole folder comes back from a backup. If the cloud then has more
  -- deeds under this device's hand than cloud.txt knows of, what was done since `start` goes on under a new hand.
  -- This shows only before the device sends anything itself, so it always asks first. Nobody can tell when the
  -- folder came back. So some deeds may count twice, which is better than none.

  -- The newest save in the cloud and its number; nil and 0 when there is none. Gives the names that had to give
  -- way (household.merge) once all of it is in `home` and on the disk. Else nil and why, and then nothing may be
  -- sent: what saving.write says, "no clock", "unreadable" with core.save.read's reason, or household.merge's.
  function saving.arrived(home, text, count, now)
    if locked then return nil, locked end
    if saving.moved() then return nil, "moved" end
    if now < CLOCK_IS_SET then return nil, "no clock" end
    local names, theirs, why = {}, nil, nil
    if text then
      theirs, why = core.save.read(text)
      if not theirs then return nil, "unreadable", why end
      hear()
      if own_deeds(theirs) > sent then
        split(home)
        local fine, why_not = saving.write(home, now)
        if not fine then return nil, why_not end
      end
      names, why = core.household.merge(home, theirs, now)
      if not names then return nil, why end
    end
    -- With deeds that the cloud doesn't have yet, `start` waits for `stored`: somebody else could get there first.
    if own_deeds(home) == own_deeds(theirs) then start = core.save.write(home) end
    if text then
      local fine, why_not = saving.write(home, now)
      if not fine then return nil, why_not end
    end
    asked, base, given = true, count, nil
    return names
  end

  -- What may be sent now, and the number of the cloud's save that is in it. Nil while there is nothing, or while
  -- something has to come first: asking the cloud, a clock that is set, or the browser, which stores later than it
  -- says. Then ask again a moment later.
  function saving.sendable(now)
    if not body_of_it or not asked or home_first or now < CLOCK_IS_SET or saving.moved() then return nil end
    local home = core.save.read(body_of_it)
    sent = math.max(sent, own_deeds(home))
    if not keep_hand() or not keep_note() then return nil end
    if not disk.kept() then return nil end
    given = body_of_it
    return body_of_it, base
  end

  -- The cloud has stored what `sendable` gave last, under this number.
  function saving.stored(count)
    if not given then return end -- an answer that comes too late
    base, start, given = count, given, nil
    keep_note() -- now, or a backup made after the game is closed would hold deeds that seem not to be sent
  end

  return saving
end
