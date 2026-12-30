-- A card to type a name on. Its keys are our own, so it works alike where there is no keyboard: on a phone, on a
-- touch screen alone, with nothing but a mouse. A real keyboard works too. Where nobody can type, or the keys would be too
-- small for a finger, it only suggests names.

-- A name is one word with at most three digits (knowledge/technical/names-and-friends.md).
local LONGEST, MOST_DIGITS = 12, 3
local LETTER = "[\1-\127\194-\244][\128-\191]*" -- one letter, however many bytes it takes

return function(app, name, done)
  local screen, typing = {}, app.world.can.type
  local letters, asked = {}, app.names

  local rows, on_keys = {}, {}
  for _, row in ipairs(app.words.list("letters")) do
    local keys = {}
    for letter in string.gmatch(row, LETTER) do
      keys[#keys + 1] = letter
      on_keys[letter] = true
    end
    rows[#rows + 1] = keys
  end

  -- The letters of this language, and those from A to Z, also with accents. No spaces and no signs.
  local function fits(letter)
    if string.find(letter, "^%d$") then
      local _, digits = string.gsub(table.concat(letters), "%d", "")
      return digits < MOST_DIGITS
    end
    return on_keys[letter] or string.find(letter, "^[A-Za-z]$")
      or string.find(letter, "^[\195-\200][\128-\191]$") and letter ~= "×" and letter ~= "÷"
  end

  local function text()
    local all = table.concat(letters)
    return string.upper(string.sub(all, 1, 1)) .. string.sub(all, 2)
  end
  local function type_in(letter)
    if #letters < LONGEST and fits(letter) then letters[#letters + 1] = letter end
  end
  local function type_all(all) for letter in string.gmatch(all, LETTER) do type_in(letter) end end
  for letter in string.gmatch(name or "", LETTER) do letters[#letters + 1] = letter end -- as it is, whatever is in it
  local function delete() letters[#letters] = nil end
  local function finish()
    local result = text()
    if result == "" then return end
    app.close_card()
    done(result)
  end
  local function another()
    letters = {}
    type_all(asked[app.core.plain.between(app.world.random, 1, #asked)])
  end

  function screen.spots()
    local view, stage, spots = app.view, app.view.stage, {}
    local function add(id, x, y, w, h, act, label)
      spots[#spots + 1] = { id = id, x = stage.x + x, y = stage.y + y, w = w, h = h, act = act, label = label }
    end
    if view.small then
      stage = { x = 0, y = 0 }
      local left, right = view.split(view.rows(1, 44)[1])
      add("another", left.x, left.y, left.w, left.h, another, app.words("adopt_other"))
      add("done", right.x, right.y, right.w, right.h, finish, app.words("name_done"))
      return spots
    end
    for r, keys in ipairs(typing and rows or {}) do
      local wide = math.min(15, math.floor(150 / #keys))
      local left = math.floor((160 - wide * #keys) / 2)
      for i, letter in ipairs(keys) do
        add("key " .. letter, left + (i - 1) * wide, 42 + (r - 1) * 20, wide - 1, 19, function() type_in(letter) end, letter)
      end
    end
    local low = 42 + #rows * 20
    if typing then add("delete", 114, low, 40, 19, delete, "<") end
    add("another", 6, low + 26, 72, 24, another, app.words("adopt_other"))
    add("done", 82, low + 26, 72, 24, finish, app.words("name_done"))
    return spots
  end

  if typing then screen.text = type_all end

  -- Real keys type; only the arrows move between the keys on the card.
  function screen.key(key)
    if typing and key == "backspace" then delete() return true end
    if (key == "return" or key == "kpenter") and not app.touch.focus then finish() return true end
  end

  function screen.draw(look)
    local stage = app.view.stage
    local middle, top = stage.x + 80, app.view.small and math.floor(app.view.h / 2) - 40 or stage.y
    look.card(stage)
    look.text(app.words("name_title"), middle, top + 7, "ink", "center")
    look.fill("snow+", stage.x + 20, top + 19, 120, 16)
    look.text(table.concat(letters) .. (typing and "_" or ""), middle, top + 23, "ink-", "center")
    for _, spot in ipairs(screen.spots()) do look.button(spot, spot.label) end
  end

  return screen
end
