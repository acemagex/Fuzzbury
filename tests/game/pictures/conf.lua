function love.conf(t)
  t.window.title = "Fuzzbury pictures"
  t.window.width = 320
  t.window.height = 240
  t.window.highdpi = false
  t.window.resizable = true -- as large as the page, in a browser
  for _, name in ipairs({ "joystick", "physics", "video" }) do t.modules[name] = false end
  if love._os ~= "Web" then t.modules.audio, t.modules.sound = false, false end -- love.js stops without them
end
