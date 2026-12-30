-- The first start: choose who moves in, its coat and its name.

return function(app)
  local screen = {}
  local at, coat = 1, 1
  local name = app.names[app.core.plain.between(app.world.random, 1, #app.names)]
  app.actor.x, app.actor.y = app.home.pet[1], app.home.pet[2]

  -- The coats come with the drawings, which may still be on their way.
  local function coats() return app.art.coats(app.species[at].name) or {} end
  local function show() app.show(app.species[at].name, coats()[coat], "baby") end
  show()
  for _, species in ipairs(app.species) do app.art.coats(species.name) end -- the others will be looked at next

  local function other(by)
    at = (at - 1 + by) % #app.species + 1
    coat = 1
    show()
    app.perform("hello")
  end

  function screen.spots()
    local b, stage, spots = app.view.buttons, app.view.stage, {}
    local function add(id, box, act)
      spots[#spots + 1] = { id = id, x = box.x, y = box.y, w = box.w, h = box.h, act = act }
    end
    add("other", b[1], function() other(1) end)
    add("coat", b[2], function()
      coat = coat % math.max(1, #coats()) + 1
      show()
    end)
    add("name", b[3], function() app.card("name", name, function(typed) name = typed end) end)
    add("adopt", b[4], function()
      if coats()[coat] then app.adopt(app.species[at].name, coats()[coat], name) end
    end)
    add("pet", { x = stage.x + 50, y = stage.y + 80, w = 60, h = 64 }, function() app.perform("stroke") end)
    return spots
  end

  function screen.key(key)
    if key == "tab" then other(1) return true end
  end

  function screen.update()
    if not app.looks.coat then show() end
  end

  function screen.draw(paint)
    local view, words, looks = app.view, app.words, app.looks
    local pose = app.actor.pose()
    paint.room(app.home.room, { {
      x = pose.x, y = pose.ground,
      draw = function(x, y) paint.pet(looks, pose, x, y + pose.y - pose.ground) end,
    } })
    paint.bars()
    local stage = view.stage
    local middle = stage.x + math.floor(stage.w / 2)
    paint.plate({ words("adopt_title") }, middle, stage.y + 4, "center")
    paint.plate({ name, words("species", looks.species) }, middle, stage.y + 22, "center")
    if not app.actor.drawing then paint.text(words("on_its_way"), middle, stage.y + 100, "ink-", "center", "snow+") end
    local labels = { other = "adopt_other", coat = "adopt_coat", name = "adopt_name", adopt = "adopt" }
    for _, spot in ipairs(screen.spots()) do
      if labels[spot.id] then paint.button(spot, words(labels[spot.id])) else paint.focus(spot) end
    end
  end

  return screen
end
