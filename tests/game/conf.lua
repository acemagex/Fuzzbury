-- The test of the game: no window, and no sound device is opened.
function love.conf(t)
  t.identity = "fuzzbury-test"
  for _, name in ipairs({ "audio", "graphics", "joystick", "keyboard", "mouse", "physics", "touch", "video", "window" }) do
    t.modules[name] = false
  end
end
