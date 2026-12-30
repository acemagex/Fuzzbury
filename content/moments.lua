-- What a pet shows when it does something: by itself, or because the player did.
--
--   seconds   how long it takes
--   path      where it goes meanwhile: x,y in whole pixels, spread evenly over the time
--   walk      it goes to another place in the room
--   hold      one of the drawing's own movements (art/species/), held still: "blink" for shut eyes
--   sign      what floats above it, from content/signs.lua
--   sound     from content/sounds.lua; "voice" is the pet's own (content/species/)

return {
  -- By itself. core/numbers.lua lists these names.
  look = { seconds = 2.4, path = "0,0 -1,0 -1,0 -1,0 0,0 1,0 1,0 1,0 0,0", sign = "what", sound = "soft" },
  wander = { walk = true, sound = "step" },
  stretch = { seconds = 1.6, path = "0,0 0,-1 0,-2 0,-2 0,-1 0,0", hold = "blink", sound = "stretch" },
  yawn = { seconds = 1.8, path = "0,0 0,-1 0,-1 0,0", hold = "blink", sound = "yawn" },
  doze = { seconds = 14, hold = "blink", sign = "zz", sound = "doze" },
  tidy = { seconds = 1.6, path = "0,0 -1,0 1,0 -1,0 1,0 -1,0 0,0", hold = "blink", sound = "tidy" },
  hop = { seconds = 0.5, path = "0,0 0,-6 0,-9 0,-10 0,-9 0,-6 0,0", sound = "hop" },

  -- Cared for. core/numbers.lua lists these names too, and they are the names of the buttons.
  feed = { seconds = 2, path = "0,0 0,1 0,0 0,1 0,0 0,1 0,0 0,1 0,0", sign = "heart", sound = "munch" },
  play = { seconds = 1.2, path = "0,0 3,-7 5,-9 3,-7 0,0 -3,-7 -5,-9 -3,-7 0,0", sign = "heart", sound = "play" },
  nap = { seconds = 9, hold = "blink", sign = "zz", sound = "doze" },
  wash = { seconds = 1.8, path = "0,0 -1,0 1,0 -1,0 1,0 -1,0 1,0 -1,0 1,0 0,0", sign = "bubbles", sound = "wash" },
  stroke = { seconds = 0.9, hold = "blink", sign = "heart", sound = "voice" },

  -- The rest.
  hello = { seconds = 0.9, path = "0,0 0,-6 0,-9 0,-6 0,0 0,-4 0,-6 0,-4 0,0", sign = "heart", sound = "hello" },
  declined = { seconds = 0.8, path = "0,0 -2,0 2,0 -2,0 2,0 0,0", sign = "no", sound = "no" },
  young = { seconds = 2.4, path = "0,0", sign = "sparks", sound = "young" },
}
