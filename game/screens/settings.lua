-- A card with the volumes, the language if there is more than one, and the pet's name.

local STEPS = 5

return function(app)
  local screen = {}
  local VOLUMES = { "effects", "music" }

  -- Where the buttons are. A small screen has a row for each volume, with the bars between the buttons.
  local function places()
    local view, stage, at = app.view, app.view.stage, {}
    if view.small then
      local rows = view.rows(#app.languages > 1 and 4 or 3, 50)
      for i, name in ipairs(VOLUMES) do
        local row = rows[i]
        at[name .. " less"] = { x = row.x, y = row.y, w = view.finger, h = row.h }
        at[name .. " more"] = { x = row.x + row.w - view.finger, y = row.y, w = view.finger, h = row.h }
      end
      if #rows == 4 then at.language = rows[3] end
      at.rename, at.back = view.split(rows[#rows])
      return at
    end
    local function box(x, y, w) return { x = stage.x + x, y = stage.y + y, w = w, h = 24 } end
    for i, name in ipairs(VOLUMES) do
      local y = 30 + (i - 1) * 32
      at[name .. " less"], at[name .. " more"] = box(62, y, 24), box(130, y, 24)
    end
    at.language, at.rename, at.back = box(62, 94, 92), box(6, 128, 72), box(82, 128, 72)
    return at
  end

  function screen.spots()
    local at, spots = places(), {}
    local function add(id, act, label)
      local box = at[id]
      spots[#spots + 1] = { id = id, x = box.x, y = box.y, w = box.w, h = box.h, act = act, label = label }
    end
    for _, name in ipairs(VOLUMES) do
      add(name .. " less", function() app.set(name, math.max(0, app.settings[name] - 1)) end, "-")
      add(name .. " more", function()
        app.set(name, math.min(STEPS, app.settings[name] + 1))
        if name == "effects" then app.world.sound.play("coin", 1) end
      end, "+")
    end
    if #app.languages > 1 then
      add("language", function()
        local now = 1
        for i, each in ipairs(app.languages) do if each == app.settings.language then now = i % #app.languages + 1 end end
        app.set("language", app.languages[now])
      end, app.words("language"))
    end
    if app.pet then
      add("rename", function()
        app.close_card()
        app.card("name", app.pet.name, app.rename)
      end, app.words("rename"))
    end
    add("back", app.close_card, app.words("back"))
    return spots
  end

  function screen.draw(look)
    local view, stage, words, at = app.view, app.view.stage, app.words, places()
    look.card(stage)
    look.text(words("settings"), stage.x + 80, view.small and at["effects less"].y - 15 or stage.y + 10, "ink-", "center")
    for _, name in ipairs(VOLUMES) do
      local y, x = at[name .. " less"].y, stage.x + 90
      if view.small then
        look.text(words(name), stage.x + 80, y + 7, "ink-", "center")
        x, y = stage.x + 63, y + 19
      else
        look.text(words(name), stage.x + 8, y + 8, "ink-")
      end
      for step = 1, STEPS do
        look.fill(step <= app.settings[name] and "leaf" or "cream-", x + (step - 1) * 7, y + 20 - step * 3, 5, step * 3)
      end
    end
    if #app.languages > 1 and not view.small then look.text(words("tongue"), stage.x + 8, stage.y + 102, "ink-") end
    for _, spot in ipairs(screen.spots()) do look.button(spot, spot.label) end
  end

  return screen
end
