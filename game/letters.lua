-- What our own letters can show of a text, and how wide that is. They come with the packed art (art/font.txt).
--
-- There are no capitals yet, so everything is shown small. A letter with an accent that isn't drawn is shown without it,
-- any other as a small box. That is only how it looks: a save keeps every name as it was typed.

local ONE = ".[\128-\191]*" -- one letter, however many bytes it takes; broken text gives letters too
local BOX = "□"
local KEPT = 60 -- more texts than one picture has
-- Behind each plain letter all that a name may have with an accent or a stroke (screens/name.lua): the small one, then
-- its capital. One without a partner stands twice. tools/check-content.js knows if one is missing.
local PAIR = "([\195-\200][\128-\191])([\195-\200][\128-\191])"
local ACCENTS =
  "aàÀáÁâÂãÃäÄåÅāĀăĂąĄǎǍǟǞǡǠǻǺȁȀȃȂȧȦcçÇćĆĉĈċĊčČdďĎđĐeèÈéÉêÊëËēĒĕĔėĖęĘěĚȅȄȇȆȩȨgĝĜğĞġĠģĢǧǦǵǴhĥĤħĦȟȞ"
  .. "iìÌíÍîÎïÏĩĨīĪĭĬįĮİİııǐǏȉȈȋȊjĵĴǰǰkķĶǩǨlĺĹļĻľĽłŁnñÑńŃņŅňŇǹǸoòÒóÓôÔõÕöÖøØōŌŏŎőŐơƠǒǑǫǪǭǬȍȌȏȎȫȪȭȬȯȮȱȰ"
  .. "rŕŔŗŖřŘȑȐȓȒsśŚŝŜşŞšŠșȘtţŢťŤŧŦțȚuùÙúÚûÛüÜũŨūŪŭŬůŮűŰųŲưƯǔǓǖǕǘǗǚǙǜǛȕȔȗȖwŵŴyýÝÿŸŷŶȳȲzźŹżŻžŽ"

-- `drawn` is { letters = "abc", wide = { 4, 4, 3 }, gap = 1 }.
return function(drawn)
  local letters, width, instead, at = {}, {}, {}, 0
  local kept, wide, count = {}, {}, 0 -- what the last texts were shown as: each picture asks for the same ones again
  for letter in string.gmatch(drawn.letters, ONE) do
    at = at + 1
    width[letter] = drawn.wide[at] + drawn.gap
  end
  for plain, all in string.gmatch(ACCENTS, "([a-z])([\128-\255]+)") do
    for small, capital in string.gmatch(all, PAIR) do
      if width[small] then
        instead[capital] = small
      elseif width[plain] then
        instead[small], instead[capital] = plain, plain
      end
    end
  end

  -- The text as it can be shown, and its width with the gap behind the last letter.
  function letters.fit(text)
    if kept[text] then return kept[text], wide[text] end
    local w = 0
    local shown = string.gsub(string.lower(text), ONE, function(letter)
      if string.find(letter, "^\204") or string.find(letter, "^\205[\128-\175]") then return "" end -- an accent by itself
      if not width[letter] then letter = instead[letter] or BOX end
      w = w + width[letter]
      return letter
    end)
    if count == KEPT then kept, wide, count = {}, {}, 0 end
    kept[text], wide[text], count = shown, w, count + 1
    return shown, w
  end

  return letters
end
