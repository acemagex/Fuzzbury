-- No window and no sound, unless it is asked to show something.
local show = false
for _, word in ipairs(arg or {}) do if word == "--show" then show = true end end

function love.conf(t)
  t.identity = "fuzzbury-art-test"
  t.window.title = "Fuzzbury art test"
  t.window.width, t.window.height = 480, 640
  for _, name in ipairs({ "audio", "joystick", "physics", "sound", "thread", "touch", "video" }) do t.modules[name] = false end
  for _, name in ipairs({ "font", "graphics", "window" }) do t.modules[name] = show end
end
