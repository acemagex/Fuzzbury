-- Nothing but a message, for when the game must not go on.

return function(app, text)
  local screen = {}
  function screen.spots() return {} end
  function screen.draw(look)
    look.room(app.home.room, {})
    look.bars()
    look.card(app.view.stage)
    local stage = app.view.stage
    for i, line in ipairs(look.lines(text, stage.w - 24)) do
      look.text(line, stage.x + 80, stage.y + 30 + i * 12, "ink-", "center")
    end
  end
  return screen
end
