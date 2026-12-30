-- A card to type a name on. Its keys are our own, so it works alike where there is no keyboard: on a phone's
-- web page, on a Raspberry Pi with nothing but a touch screen, with a mouse alone. A real keyboard works too.

local LONGEST = 12 -- letters
local LETTER = "[%z\1-\127\194-\244][\128-\191]*" -- one letter, however many bytes it takes

return function(app, name, done)
  local screen = {}
  local letters, asked = {}, app.names
  for letter in string.gmatch(name or "", LETTER) do letters[#letters + 1] = letter end

  local rows = {}
  for _, row in ipairs(app.words.list("letters")) do
    local keys = {}
    for letter in string.gmatch(row, LETTER) do keys[#keys + 1] = letter end
    rows[#rows + 1] = keys
  end

  local function text()
    local all = table.concat(letters)
    all = string.gsub(string.gsub(all, "^ +", ""), " +$", "")
    return string.upper(string.sub(all, 1, 1)) .. string.sub(all, 2)
  end
  local function type_in(letter)
    if #letters < LONGEST then letters[#letters + 1] = letter end
  end
  local function delete() letters[#letters] = nil end
  local function finish()
    local result = text()
    if result == "" then return end
    app.close_card()
    done(result)
  end
  local function another()
    letters = {}
    for letter in string.gmatch(asked[1 + math.floor(app.world.random() * #asked)], LETTER) do letters[#letters + 1] = letter end
  end

  function screen.spots()
    local stage, spots = app.view.stage, {}
    local function add(id, x, y, w, h, act, label)
      spots[#spots + 1] = { id = id, x = stage.x + x, y = stage.y + y, w = w, h = h, act = act, label = label }
    end
    for r, keys in ipairs(rows) do
      local wide = math.min(15, math.floor(150 / #keys))
      local left = math.floor((160 - wide * #keys) / 2)
      for i, letter in ipairs(keys) do
        add("key " .. letter, left + (i - 1) * wide, 42 + (r - 1) * 20, wide - 1, 19, function() type_in(letter) end, letter)
      end
    end
    local low = 42 + #rows * 20
    add("space", 24, low, 70, 19, function() type_in(" ") end, "")
    add("delete", 96, low, 40, 19, delete, "<")
    add("another", 6, low + 26, 72, 24, another, app.words("adopt_other"))
    add("done", 82, low + 26, 72, 24, finish, app.words("name_done"))
    return spots
  end

  function screen.text(typed)
    for letter in string.gmatch(typed, LETTER) do
      -- With the arrows on a key, the space bar presses that key instead (game/touch.lua).
      if string.byte(letter) >= 32 and not (letter == " " and app.touch.focus) then type_in(letter) end
    end
  end

  -- Real keys type; only the arrows move between the keys on the card.
  function screen.key(key)
    if key == "backspace" then delete() return true end
    if key == "return" or key == "kpenter" then
      if app.touch.focus then return false end
      finish()
      return true
    end
    return key == "space" and not app.touch.focus
  end

  function screen.draw(paint)
    local stage = app.view.stage
    local middle = stage.x + 80
    paint.card(stage)
    paint.text(app.words("name_title"), middle, stage.y + 7, "ink", "center")
    paint.fill("snow+", stage.x + 20, stage.y + 19, 120, 16)
    paint.text(table.concat(letters) .. "_", middle, stage.y + 23, "ink-", "center")
    for _, spot in ipairs(screen.spots()) do paint.button(spot, spot.label) end
  end

  return screen
end
