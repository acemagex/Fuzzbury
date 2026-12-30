-- On the web page the game starts with what its first picture needs; the rest comes in parts while it runs.
--
-- The game prints "[want] species/cat", the page fetches parts/species/cat.zip and lays it down as
-- /parts/species-cat.zip, and here it becomes a part of the game's files. Everywhere else nothing is
-- ever missing, so nothing is ever wanted. tools/game.js decides what is in which part.

local LOOK = 0.15 -- seconds between two looks

return function(say, arrived)
  local parts, wanted, rest = {}, {}, 0

  function parts.want(name)
    if wanted[name] then return end
    wanted[name] = true
    say("[want] %s", name)
  end

  function parts.update(dt)
    rest = rest - dt
    if rest > 0 or not next(wanted) then return end
    rest = LOOK
    for name in pairs(wanted) do
      local file = string.gsub(name, "/", "-") .. ".zip"
      local found = io.open("/parts/" .. file, "rb")
      if found then
        local bytes = found:read("*a")
        found:close()
        local fine = love.filesystem.mount(love.filesystem.newFileData(bytes, file), file, "", true)
        say(fine and "[part] %s" or "[part failed] %s", name)
        wanted[name] = nil
        if fine then arrived(name) end
        return -- the list has changed; the next one comes with the next look
      end
    end
  end

  return parts
end
