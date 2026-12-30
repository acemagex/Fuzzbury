-- Makes one line for each scene of the day in day.lua, out of everything that was drawn, sounded and was saved until then:
-- "phone, adopted: 12 pictures, 345 things, 6789". Two platforms that tell the same line did the same.
--
--   lines = this(digits, wanted)         `digits` of core/plain.lua, and the title of a scene to keep whole, or nil
--   lines.tell(text), lines.picture()    something was told, a picture was drawn
--   lines.scene(title)                   gives its line, and a list of everything in it if it is the wanted one
--   lines[1], ...                        all lines so far

return function(digits, wanted)
  local lines, pictures, things, sum, everything = {}, 0, 0, 0, {}
  function lines.tell(text)
    things = things + 1
    if wanted then everything[things] = text end
    for i = 1, #text do sum = (sum * 31 + string.byte(text, i)) % 65521 end
    sum = (sum * 31 + 10) % 65521
  end
  function lines.picture() pictures = pictures + 1 end
  function lines.scene(title)
    local line = string.format("%s: %s pictures, %s things, %s", title, digits(pictures), digits(things), digits(sum))
    local all = title == wanted and everything or {}
    lines[#lines + 1] = line
    pictures, things, sum, everything = 0, 0, 0, {}
    return line, all
  end
  return lines
end
