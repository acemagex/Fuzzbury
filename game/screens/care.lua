-- What the pet needs, on a small screen: a card with a large button for each. It closes after a tap, so that one sees what
-- the pet makes of it. A larger screen has these buttons on the home itself.

-- Two rows above the way back.
local function above(view) return view.rows(2, 60, view.row.y - 4) end

return function(app, cares, needs)
  local core, screen = app.core, {}

  function screen.spots()
    local view, spots = app.view, {}
    local rows = above(view)
    local function add(id, box, act)
      spots[#spots + 1] = { id = id, x = box.x, y = box.y, w = box.w, h = box.h, act = act }
    end
    for i, what in ipairs(cares) do
      local left, right = view.split(rows[math.ceil(i / 2)])
      add(what, i % 2 == 1 and left or right, function()
        app.close_card()
        app.care(what)
      end)
    end
    add("back", view.row, app.close_card)
    return spots
  end

  function screen.draw(look)
    local view, words = app.view, app.words
    look.card(view.stage)
    look.text(words("care"), math.floor(view.w / 2), above(view)[1].y - 15, "ink-", "center")
    for _, spot in ipairs(screen.spots()) do
      local need = needs[spot.id]
      look.button(spot, words(spot.id), need and core.pet.level(app.pet, need), core.numbers.mood.low / 100)
    end
  end

  return screen
end
