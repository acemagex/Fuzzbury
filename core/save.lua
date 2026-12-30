-- A household as text, and back.
--
--   fuzzbury 2                    the version; upgrades.lua brings older ones up to date
--   purse k3v9x2ma forgiven 7     for which homes a debt was forgiven, see household.lua
--   pet k3v9x2ma name Bo          kind, which one, what, value; %20 stands for a space
--   sum 4711 1234                 tells whether anything above was damaged
--
-- The first and the last line stay like this in every version, so that an old game can tell
-- a newer save from a damaged one.

return function(numbers, plain, pet, household, upgrades)
  local save = { version = #upgrades + 1 }

  local TEXTS = { "species", "coat", "personality", "name", "named_by" }
  local WHOLES = { "named", "named_deed", "grown", "lives", "company", "poops", "poop_in", "seen" }
  for _, need in ipairs(pet.needs) do WHOLES[#WHOLES + 1] = need end
  local COUNTS = { "deeds", "earned", "spent" }

  local function pack(text)
    return (string.gsub(text, "[^A-Za-z0-9_%-]", function(letter)
      return string.format("%%%02X", string.byte(letter))
    end))
  end

  local function unpack_text(text)
    return (string.gsub(text, "%%([0-9A-F][0-9A-F])", function(code)
      return string.char(tonumber(code, 16))
    end))
  end

  -- Adler-32, in two whole numbers that fit every device.
  local function sum_line(text)
    local a, b = 1, 0
    for i = 1, #text do
      a = (a + string.byte(text, i)) % 65521
      b = (b + a) % 65521
    end
    return "sum " .. plain.digits(a) .. " " .. plain.digits(b) .. "\n"
  end

  function save.write(h)
    local lines = { "fuzzbury " .. plain.digits(save.version) }
    local function add(kind, id, field, value)
      lines[#lines + 1] = kind .. " " .. id .. " " .. field .. " " .. value
    end
    for _, group in ipairs(plain.keys(h.debts)) do add("purse", group, "forgiven", plain.digits(h.debts[group])) end
    for _, hand in ipairs(plain.keys(h.hands)) do
      for _, field in ipairs(COUNTS) do add("hand", hand, field, plain.digits(h.hands[hand][field])) end
    end
    for _, id in ipairs(plain.keys(h.pets)) do
      local p = h.pets[id]
      for _, field in ipairs(TEXTS) do add("pet", id, field, pack(p[field])) end
      for _, field in ipairs(WHOLES) do add("pet", id, field, plain.digits(p[field])) end
      for _, hand in ipairs(plain.keys(p.given)) do
        for _, need in ipairs(pet.needs) do
          if p.given[hand][need] > 0 then add("given", id, hand .. "." .. need, plain.digits(p.given[hand][need])) end
        end
      end
    end
    local text = table.concat(lines, "\n") .. "\n"
    return text .. sum_line(text)
  end

  local function lines_of(body)
    local raw = { purse = {}, hand = {}, pet = {}, given = {} }
    for line in string.gmatch(body, "([^\n]*)\n") do
      local kind, id, field, value = string.match(line, "^([a-z_]+) ([^ ]+) ([^ ]+) ([^ ]*)$")
      if not kind then error("not a line of a save: " .. line) end
      raw[kind] = raw[kind] or {}
      raw[kind][id] = raw[kind][id] or {}
      if raw[kind][id][field] then error("twice in the save: " .. line) end
      raw[kind][id][field] = value
    end
    return raw
  end

  -- Takes a field out of the raw lines, so that what is left over was never understood.
  local function take(fields, field)
    local value = fields[field]
    if not value then error("missing in the save: " .. field) end
    fields[field] = nil
    return value
  end

  local function take_whole(fields, field)
    local number = plain.whole(take(fields, field))
    if not number then error("not a whole number: " .. field) end
    return number
  end

  local function nothing_left(raw)
    for kind, ids in pairs(raw) do
      for _, fields in pairs(ids) do
        local field = next(fields)
        if field then error("unknown in this version: " .. kind .. " " .. field) end
      end
    end
  end

  local function build(raw, hand)
    local h = household.new(hand)
    if next(raw.hand) and not next(raw.purse) then error("missing in the save: purse") end
    for group, fields in pairs(raw.purse) do h.debts[group] = take_whole(fields, "forgiven") end
    h.forgiven = household.forgiven(h.debts)
    for id, fields in pairs(raw.hand) do
      local counts = {}
      for _, field in ipairs(COUNTS) do counts[field] = take_whole(fields, field) end
      h.hands[id] = counts
    end
    for id, fields in pairs(raw.pet) do
      local p = { id = id, given = {}, pause = 0 }
      for _, field in ipairs(TEXTS) do p[field] = unpack_text(take(fields, field)) end
      for _, field in ipairs(WHOLES) do p[field] = take_whole(fields, field) end
      if not h.hands[p.named_by] then error("named by nobody: " .. id) end
      pet.fit(p)
      h.pets[id] = p
    end
    for id, fields in pairs(raw.given) do
      local p = h.pets[id]
      if not p then error("given to nobody: " .. id) end
      for _, giver in ipairs(plain.keys(h.hands)) do
        for _, need in ipairs(pet.needs) do
          local field = giver .. "." .. need
          if fields[field] then
            if not p.given[giver] then
              p.given[giver] = {}
              for _, each in ipairs(pet.needs) do p.given[giver][each] = 0 end
            end
            p.given[giver][need] = take_whole(fields, field)
          end
        end
      end
    end
    nothing_left(raw)
    if household.coins(h) < 0 then error("more coins spent than there were") end
    return h
  end

  -- The household in a text. `hand` is this device's own; leave it out for a copy that is only merged.
  -- When it can't be read: nil, then why, then the details for a log. It never stops with an error.
  --   "damaged"   the sum is wrong, so something happened to the text
  --   "newer"     made by a newer game: update, and keep the save
  --   "unknown"   the sum is right, and still it makes no sense here: a mistake of ours. Keep the save, too
  function save.read(text, hand)
    if type(text) ~= "string" then return nil, "damaged", "there is no text" end
    local body, sum = string.match(text, "^(.*\n)(sum [0-9]+ [0-9]+\n)$")
    if not body or sum ~= sum_line(body) then return nil, "damaged", "the sum is missing or wrong" end
    local first, rest = string.match(body, "^fuzzbury ([0-9]+)\n(.*)$")
    local version = plain.whole(first)
    if not version or version < 1 then return nil, "unknown", "the version is missing" end
    if version > save.version then return nil, "newer", "version " .. first end

    local fine, result = pcall(function()
      local raw = lines_of(rest)
      for step = version, save.version - 1 do upgrades[step](raw) end
      return build(raw, hand)
    end)
    if fine then return result end
    return nil, "unknown", tostring(result)
  end

  return save
end
