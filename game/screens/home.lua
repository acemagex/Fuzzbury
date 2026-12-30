-- The home: the room with the pet in it, what the pet needs, and the buttons to care for it. On a small screen one button
-- opens a card with those (care.lua).

local CARES = { "feed", "play", "nap", "wash" } -- the buttons; stroking is a touch of the pet itself
local FLOAT = 1.3 -- seconds that "+2" stays above the pet

return function(app)
  local core, screen = app.core, {}
  local floats = {}
  local needs = {}
  for _, what in ipairs(CARES) do needs[what] = core.numbers.cares[what].need end

  -- From the room to the view.
  local function place(x, y)
    local window = app.view.window
    return window.x + x - window.from_x, window.y + y - window.from_y
  end

  function screen.float(text)
    floats[#floats + 1] = { text = text, at = 0, x = app.actor.x, y = app.actor.y }
  end

  function screen.spots()
    local view, spots = app.view, {}
    local function add(id, x, y, w, h, act, rub)
      spots[#spots + 1] = { id = id, x = x, y = y, w = w, h = h, act = act, rub = rub }
    end
    local function settings() app.card("settings") end
    if view.small then
      local care, gear = view.split(view.row, view.row.w - view.finger - 4)
      add("care", care.x, care.y, care.w, care.h, function() app.card("care", CARES, needs) end)
      add("settings", gear.x, gear.y, gear.w, gear.h, settings)
    else
      for i, what in ipairs(CARES) do
        local b = view.buttons[i]
        add(what, b.x, b.y, b.w, b.h, function() app.care(what) end)
      end
    end

    for i, thing in ipairs(app.art.room(app.home.room).things) do
      if app.home.uses[thing.name] == "music" then
        local x, y = place(thing.x, thing.y)
        local w, h = app.art.size(thing.name)
        if not view.small or view.sees(x - math.floor(w / 2), y - h, w, h) then
          add("radio " .. i, x - math.floor(w / 2), y - h, w, h, app.radio)
        end
      end
    end
    local x, y = place(app.actor.x, app.actor.y)
    local w, h = 48, 48
    if app.actor.drawing then w, h = app.actor.drawing.w, app.actor.drawing.h end
    local function stroke() app.care("stroke") end
    add("pet", x - math.floor(w / 2), y - h, w, h, stroke, stroke)
    for i = 1, app.pet.poops do
      local px, py = place(app.home.poops[i][1], app.home.poops[i][2])
      local size = view.small and 36 or 24
      add("poop " .. i, px - math.floor(size / 2), py - size + 6, size, size, app.clean_up)
    end
    if core.pet.can_turn_young(app.pet) then
      add("young", view.stage.x + 30, view.stage.y + 60, view.stage.w - 60, view.small and 30 or 20, app.turn_young)
    end

    local news = view.news
    if view.wide then
      add("settings", news.x + math.floor((news.w - 30) / 2), news.h - 34, 30, 30, settings)
    elseif news then
      add("settings", news.w - 25, news.h - 24, 24, 24, settings)
    end
    return spots
  end

  function screen.update(dt)
    for i = #floats, 1, -1 do
      floats[i].at = floats[i].at + dt
      if floats[i].at > FLOAT then table.remove(floats, i) end
    end
  end

  function screen.lively() return #floats > 0 end

  function screen.draw(look)
    local view, pet, words = app.view, app.pet, app.words
    local pose = app.actor.pose()
    local looks = app.looks
    if pose.young and app.was and math.floor(pose.young * pose.young * 24) % 2 == 0 and pose.young < 0.9 then looks = app.was end

    local standing = {}
    for i = 1, pet.poops do
      standing[i] = { y = app.home.poops[i][2], draw = function(x, y) look.sign("poop", x, y) end, x = app.home.poops[i][1] }
    end
    standing[#standing + 1] = {
      x = pose.x, y = pose.ground,
      draw = function(x, y) look.pet(looks, pose, x, y + pose.y - pose.ground) end,
    }
    look.room(app.home.room, standing)
    for _, float in ipairs(floats) do
      local x, y = place(float.x, float.y)
      look.text(float.text, x + 14, y - 40 - math.floor(float.at * 12), "ink-", "center", "snow+")
    end

    look.bars()
    local mood = words("mood", core.pet.mood(pet))
    local age = words("age", core.pet.age(pet))
    local coins = tostring(core.household.coins(app.household))
    local news = view.news
    if view.small then
      local lines = { pet.name, age .. ", " .. mood }
      local named, counted = look.plate_width(lines), look.plate_width({ coins }) + 2
      local y = math.max(view.plates, view.fit(named + counted, 25, view.plates))
      local x = math.floor((view.w - named - counted) / 2)
      look.plate(lines, x, y)
      look.plate({ "", coins }, x + named + 2, y)
      look.sign("coin", x + named + 2 + math.floor((counted - 2) / 2), y + 12)
    elseif view.wide then
      look.sign("coin", news.x + math.floor(news.w / 2), news.y + 16)
      look.text(coins, news.x + math.floor(news.w / 2), news.y + 19, "ink-", "center")
      look.plate({ pet.name, age .. ", " .. mood }, view.window.x + 3, view.window.y + 3)
    else
      local base = news.y + news.h - 22
      look.text(pet.name, 5, base, "ink-")
      look.text(age .. ", " .. mood, 5, base + 10, "ink")
      look.text(coins, news.w - 28, base + 5, "ink-", "right")
      look.sign("coin", news.w - 32 - look.width(coins), base + 13)
    end

    for _, spot in ipairs(screen.spots()) do
      if needs[spot.id] then
        look.button(spot, words(spot.id), core.pet.level(pet, needs[spot.id]), core.numbers.mood.low / 100)
      elseif spot.id == "care" then
        local levels = {}
        for i, what in ipairs(CARES) do levels[i] = core.pet.level(pet, needs[what]) end
        look.button(spot, words("care"), levels, core.numbers.mood.low / 100)
      elseif spot.id == "settings" then
        look.button(spot, nil, nil, nil, "gear")
      elseif spot.id == "young" then
        look.button(spot, words("young"))
      else
        look.focus(spot)
      end
    end
  end

  return screen
end
