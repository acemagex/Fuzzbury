-- Nothing but a message, for when the game must not go on.

return function(app, text)
  local screen = {}
  function screen.spots() return {} end
  function screen.draw(paint)
    paint.room(app.home.room, {})
    paint.bars()
    paint.card(app.view.stage)
    local stage = app.view.stage
    for i, line in ipairs(paint.lines(text, stage.w - 24)) do
      paint.text(line, stage.x + 80, stage.y + 30 + i * 12, "ink-", "center")
    end
  end
  return screen
end
