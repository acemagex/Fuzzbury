function love.conf(t)
  t.identity = "fuzzbury-engine-test" -- the name of the folder that keeps the save
  t.version = "11.5"
  t.window.title = "Fuzzbury engine test"
  t.window.width = 960
  t.window.height = 540
  t.window.resizable = true -- on a web page this makes the picture follow the page's size
  t.window.highdpi = true -- use every pixel of a sharp screen...
  t.window.usedpiscale = false -- ...and count in real pixels everywhere
  t.modules.joystick = false
  t.modules.physics = false
  t.modules.video = false
end
