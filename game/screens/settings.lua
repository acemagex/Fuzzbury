-- A card with the volumes, the language if there is more than one, and the pet's name.

local STEPS = 5

return function(app)
  local screen = {}
  local VOLUMES = { "effects", "music" }

  function screen.spots()
    local stage, spots = app.view.stage, {}
    local function add(id, x, y, w, act, label)
      spots[#spots + 1] = { id = id, x = stage.x + x, y = stage.y + y, w = w, h = 24, act = act, label = label }
    end
    for i, name in ipairs(VOLUMES) do
      local y = 30 + (i - 1) * 32
      add(name .. " less", 62, y, 24, function() app.set(name, math.max(0, app.settings[name] - 1)) end, "-")
      add(name .. " more", 130, y, 24, function()
        app.set(name, math.min(STEPS, app.settings[name] + 1))
        if name == "effects" then app.world.sound.play("coin", 1) end
      end, "+")
    end
    if #app.languages > 1 then
      add("language", 62, 94, 92, function()
        local at = 1
        for i, each in ipairs(app.languages) do if each == app.settings.language then at = i % #app.languages + 1 end end
        app.set("language", app.languages[at])
      end, app.words("language"))
    end
    if app.pet then
      add("rename", 6, 128, 72, function()
        app.close_card()
        app.card("name", app.pet.name, app.rename)
      end, app.words("rename"))
    end
    add("back", 82, 128, 72, app.close_card, app.words("back"))
    return spots
  end

  function screen.draw(look)
    local stage, words = app.view.stage, app.words
    look.card(stage)
    look.text(words("settings"), stage.x + 80, stage.y + 10, "ink-", "center")
    for i, name in ipairs(VOLUMES) do
      local y = stage.y + 30 + (i - 1) * 32
      look.text(words(name), stage.x + 8, y + 8, "ink-")
      for step = 1, STEPS do
        look.fill(step <= app.settings[name] and "leaf" or "cream-", stage.x + 90 + (step - 1) * 7, y + 20 - step * 3, 5, step * 3)
      end
    end
    if #app.languages > 1 then look.text(words("tongue"), stage.x + 8, stage.y + 102, "ink-") end
    for _, spot in ipairs(screen.spots()) do look.button(spot, spot.label) end
  end

  return screen
end
