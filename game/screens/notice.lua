-- Nothing but a message, for when the game must not go on.

return function(app, text)
  local screen = {}
  function screen.spots() return {} end
  function screen.draw(look)
    look.room(app.home.room, {})
    look.bars()
    look.card(app.view.stage)
    local view, stage = app.view, app.view.stage
    local lines = look.lines(text, stage.w - 24)
    local top = view.small and math.floor(view.h / 2 - #lines * 6) - 12 or stage.y + 30
    for i, line in ipairs(lines) do look.text(line, stage.x + 80, top + i * 12, "ink-", "center") end
  end
  return screen
end
