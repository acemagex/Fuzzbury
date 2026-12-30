function love.conf(t)
  t.identity = "fuzzbury" -- the name of the folder with the save. Never change it: every pet lives there
  t.version = "11.5"
  t.window.title = "Fuzzbury"
  t.window.width = 960
  t.window.height = 640
  t.window.minwidth = 240
  t.window.minheight = 232
  t.window.fullscreen = love._os == "Android" -- else the phone's own bars stay on the screen
  t.window.resizable = true -- on a web page this makes the picture follow the page's size
  t.window.highdpi = true -- use every pixel of a sharp screen...
  t.window.usedpiscale = false -- ...and count in real pixels everywhere
  t.accelerometerjoystick = false
  t.modules.joystick = false
  t.modules.physics = false
  t.modules.video = false
end
