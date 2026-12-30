-- What a player sets on this device: volumes from 0 to 5, and the language. `radio` is the volume that the
-- radio in the room comes back with; music itself starts at 0, since nothing plays on and on unasked.
-- Lost settings cost nobody a pet, so one file is enough, and what it lacks gets the usual value.

local FILE = "settings.txt"
local USUAL = { effects = 4, music = 0, radio = 3, language = "en" }

return function(disk)
  local settings = {}
  for name, value in pairs(USUAL) do settings[name] = value end
  for name, value in string.gmatch(disk.read(FILE) or "", "([a-z]+) ([a-zA-Z0-9-]+)\n") do
    if type(USUAL[name]) == "number" then
      settings[name] = math.max(0, math.min(5, math.floor(tonumber(value) or USUAL[name])))
    elseif USUAL[name] then
      settings[name] = value
    end
  end

  function settings.set(name, value)
    if USUAL[name] == nil then error("no such setting: " .. tostring(name)) end
    settings[name] = type(value) == "number" and math.floor(value) or value -- else it can be written as "2.0"
    local lines = {}
    for each in pairs(USUAL) do lines[#lines + 1] = each .. " " .. tostring(settings[each]) .. "\n" end
    table.sort(lines)
    return disk.write(FILE, table.concat(lines))
  end

  return settings
end
