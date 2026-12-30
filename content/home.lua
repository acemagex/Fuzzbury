-- How a pet uses its home. What stands in the room, and where, comes with the room's drawing (art/rooms/).
-- Places are x,y in the room, and lie in its middle part, which every screen shows.

return {
  room = "mint",
  pet = { 120, 222 }, -- where it likes to sit
  walks = { 72, 188, 168, 234 }, -- the floor it wanders over: left, top, right, bottom
  poops = { { 62, 226 }, { 178, 214 }, { 84, 234 } },
  uses = { radio = "music" }, -- what a tap on a thing does
}
