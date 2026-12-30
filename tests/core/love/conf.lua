-- LÖVE only lends its LuaJIT here: no window, no sound.
function love.conf(t)
  for _, name in ipairs({ "audio", "font", "graphics", "image", "joystick", "keyboard", "mouse", "physics",
    "sound", "system", "thread", "touch", "video", "window" }) do
    t.modules[name] = false
  end
end
