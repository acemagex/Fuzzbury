-- Reads the packed drawings, which `node tools/art.js pack` makes from art/. It knows their form and
-- nothing else: which species, coats, things and rooms there are, and how big, stands in the pack.
--
-- `load` is the one of game/platform.lua: a species may still be on its way.

return function(load)
  local pack = { index = load("art.pack") or error("the drawings are missing: node tools/art.js pack") }
  if pack.index.form ~= 1 then error("game/pack.lua can't read drawings of form " .. tostring(pack.index.form)) end

  local tables, rooms = {}, {}
  -- A drawing by its path, such as "species/dog", or nil while it isn't there.
  function pack.at(path)
    if not tables[path] then tables[path] = load("art." .. string.gsub(path, "/", ".")) end
    return tables[path]
  end
  function pack.drawing(folder, name) return pack.at(folder .. "/" .. name) end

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

  -- Which of its coats has this name; the first one if none has.
  function pack.coat(drawing, name)
    for i, coat in ipairs(drawing.coats) do
      if coat.name == name then return i end
    end
    return 1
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
  -- without `move_tick` its first step is held. The breath goes on all the while.
  function pack.frame(drawing, tick, move, move_tick)
    local breath = drawing.breath
    local at = stretch(breath, tick % breath.length)
    if not move then return breath[at][2] end
    return move[move_tick and stretch(move, move_tick) or 1][1 + at]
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
