-- What a pet shows on the screen: where it stands and what it is doing. How it feels is core/'s business.
--
-- Two things go on at once: an act from content/moments.lua, started by `play`, and in between the
-- drawing's own small movements (a blink, an ear), which it does by itself now and then.

local WALK = { steps = 20, glides = 8 } -- art pixels a second
local REST = { 3, 9 } -- seconds between two small movements
-- A pocket board's numbers have 24 bits: a clock that only counts on would get rough there, and stand still after weeks.
local LONG = 1000

return function(moments, home, random)
  local actor = {
    x = home.pet[1], y = home.pet[2],
    gait = "steps",
    drawing = nil, -- the pack's drawing of this species and age, once it is there
    clock = random() * 4, -- so that no two pets breathe in step
    act = nil,
  }
  local small, rest = nil, 2 -- the small movement and when it began, or how long until the next

  local function any(low, high) return low + random() * (high - low) end

  -- Gives the moment, for its sound. `unasked` moments wait their turn: they never cut another short.
  function actor.play(name, unasked)
    if unasked and actor.act then return nil end
    local moment = moments[name] or error("content/moments.lua has no " .. tostring(name))
    local act = { name = name, at = 0, seconds = moment.seconds, hold = moment.hold, sign = moment.sign }
    if moment.walk then
      local left, top, right, bottom = home.walks[1], home.walks[2], home.walks[3], home.walks[4]
      act.from = { actor.x, actor.y }
      act.to = { math.floor(any(left, right)), math.floor(any(top, bottom)) }
      local dx, dy = act.to[1] - actor.x, act.to[2] - actor.y
      act.seconds = math.max(0.5, math.sqrt(dx * dx + dy * dy) / (WALK[actor.gait] or WALK.steps))
    elseif moment.path then
      act.path = {}
      for x, y in string.gmatch(moment.path, "(-?%d+),(-?%d+)") do act.path[#act.path + 1] = { tonumber(x), tonumber(y) } end
    end
    actor.act = act
    return moment
  end

  local function next_small()
    local list = actor.drawing and actor.drawing.moments
    if not list or #list == 0 then return nil end
    local all = 0
    for _, move in ipairs(list) do all = all + move.weight end
    local pick = random() * all
    for _, move in ipairs(list) do
      pick = pick - move.weight
      if pick < 0 then return { move = move, at = 0 } end
    end
    return { move = list[#list], at = 0 }
  end

  function actor.update(dt)
    actor.clock = actor.clock + dt
    if actor.clock > LONG and actor.drawing then -- back by whole breaths, so nobody sees it
      actor.clock = actor.clock % (actor.drawing.breath.length / 10)
    end
    local act = actor.act
    if act then
      act.at = act.at + dt
      if act.to then
        local along = math.min(1, act.at / act.seconds)
        actor.x = math.floor(act.from[1] + (act.to[1] - act.from[1]) * along + 0.5)
        actor.y = math.floor(act.from[2] + (act.to[2] - act.from[2]) * along + 0.5)
      end
      if act.at >= act.seconds then actor.act = nil end
    end
    if small then
      small.at = small.at + dt
      if small.at * 10 >= small.move.length then small, rest = nil, any(REST[1], REST[2]) end
    else
      rest = rest - dt
      if rest <= 0 and not (act and act.hold) then small, rest = next_small(), REST[1] end
    end
  end

  -- Another species or age: its movements aren't the same.
  function actor.wear(drawing, gait)
    if drawing == actor.drawing then return end
    actor.drawing, actor.gait, small, rest = drawing, gait or "steps", nil, 2
  end

  -- What to draw now. Times are in tenths of a second, like in art/.
  function actor.pose()
    local act = actor.act
    local dx, dy = 0, 0
    if act and act.path then
      local at = act.path[math.min(#act.path, 1 + math.floor(act.at / act.seconds * #act.path))]
      dx, dy = at[1], at[2]
    elseif act and act.to and actor.gait == "steps" then
      dy = -2 * (math.floor(act.at * 8) % 2)
    end
    return {
      x = actor.x + dx, y = actor.y + dy, ground = actor.y,
      tick = math.floor(actor.clock * 10),
      drawing = actor.drawing, move = small and small.move, move_tick = small and math.floor(small.at * 10),
      hold = act and act.hold,
      sign = act and act.sign, sign_at = act and act.at,
      young = act and act.name == "young" and act.at / act.seconds or nil,
    }
  end

  return actor
end
