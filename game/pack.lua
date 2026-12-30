-- Reads the packed drawings, which `node tools/art.js pack` makes from art/. It knows their form and
-- nothing else: which species, coats, things and rooms there are, and how big, stands in the pack.
--
-- `read_table(path)` gives the table in a Lua file, or nil while it isn't there. On the web page a species
-- may still be on its way; `want(part)` asks for it.

return function(read_table, want)
  local pack = { index = read_table("art/pack.lua") or error("the drawings are missing: node tools/art.js pack") }
  if pack.index.form ~= 1 then error("game/pack.lua can't read drawings of form " .. tostring(pack.index.form)) end

  local tables, rooms = {}, {}
  function pack.drawing(folder, name)
    local path = folder .. "/" .. name
    if not tables[path] then
      tables[path] = read_table("art/" .. path .. ".lua")
      if not tables[path] then want(path) end
    end
    return tables[path]
  end

  -- One age of a species: { w, h, shadow, breath, moments, frames, picture }, or nil while it isn't there.
  function pack.species(name, age)
    local drawing = pack.drawing("species", name)
    return drawing and drawing.ages[age]
  end

  function pack.coats(species)
    local drawing = pack.drawing("species", species)
    if not drawing then return nil end
    local names = {}
    for i, coat in ipairs(drawing.coats) do names[i] = coat.name end
    return names
  end

  function pack.size(thing)
    local one = pack.drawing("things", thing).ages.one
    return one.w, one.h
  end

  -- A room: { w, h, middle = { x, y, w, h }, things = { { name, x, y, coat }, ... } }.
  function pack.room(name)
    if not rooms[name] then
      local room = pack.drawing("rooms", name)
      rooms[name] = {
        w = room.ages.one.w, h = room.ages.one.h, middle = room.middle,
        things = room.things,
      }
    end
    return rooms[name]
  end

  -- Which stretch of a movement a tick falls into. A stretch is { ticks, ... }.
  local function stretch(movement, tick)
    for i = 1, #movement do
      tick = tick - movement[i][1]
      if tick < 0 then return i end
    end
    return #movement
  end

  -- The number of the frame to show. `move` is one of the drawing's moments, `move_tick` how far it is;
  -- without `move_tick` it is held still. The breath goes on all the while.
  function pack.frame(drawing, tick, move, move_tick)
    local breath = drawing.breath
    local at = stretch(breath, tick % breath.length)
    if not move then return breath[at][2] end
    local longest = 1
    for i = 2, #move do
      if move[i][1] > move[longest][1] then longest = i end
    end
    return move[move_tick and stretch(move, move_tick) or longest][1 + at]
  end

  function pack.moment(drawing, name)
    for _, moment in ipairs(drawing and drawing.moments or {}) do
      if moment.name == name then return moment end
    end
  end

  -- A colour by its name in art/palette.txt: "cream" is the plain one, "cream+" light, "cream-" dark and
  -- "cream*" the line.
  local TONES = { ["*"] = 0, ["-"] = 1, [""] = 2, ["+"] = 3 }
  function pack.colour(name)
    local family, mark = string.match(name, "^(%a+)([*+-]?)$")
    if not pack.index.families[family] then error("art/palette.txt has no colour " .. tostring(name)) end
    return pack.index.colours[pack.index.families[family] + TONES[mark]]
  end

  return pack
end
