-- Every word of the game, in English. To translate it, copy this file, name it after the language
-- (de.lua, fr.lua) and change what stands on the right. {name} and the like get filled in.
-- A word that a translation lacks shows up in English.

return {
  language = "english",
  letters = { "qwertyuiop", "asdfghjkl", "zxcvbnm" }, -- the keys for typing a name

  adopt_title = "who moves in?",
  adopt_coat = "coat",
  adopt_name = "name",
  adopt_other = "other",
  adopt = "adopt",
  adopted = "welcome home, {name}!",

  care = "care", -- opens the four below on a small screen
  feed = "feed",
  play = "play",
  nap = "nap",
  wash = "wash",
  declined = "{name} has had enough",
  young = "be young again",
  young_done = "{name} is a baby again!",

  mood = {
    happy = "happy", content = "content", hungry = "hungry", bored = "bored", sleepy = "sleepy",
    grubby = "grubby", grumpy = "grumpy",
  },
  age = { baby = "baby", adult = "adult", elder = "elder" },
  species = { dog = "dog", cat = "cat", snail = "snail" },

  settings = "settings",
  effects = "sounds",
  music = "music",
  tongue = "language",
  rename = "new name",
  back = "back",
  on_its_way = "on its way...",

  name_title = "what's the name?",
  name_done = "done",

  save_older = "the last save was damaged. this is the one before it.",
  save_lost = "the save could not be read. it is kept, in case it can be repaired.",
  save_failed = "this isn't saved yet. if that stays, the disk may be full.", -- the web page says this one, too
  save_newer = "a newer fuzzbury saved this home. please update the game. nothing was changed.",
  save_unknown = "this fuzzbury can't read your home. an update should help. nothing was changed.",
  save_unread = "your home can't be read right now. nothing was changed. please start fuzzbury again.",

  -- The web page says these itself, when the game can't (tools/game.js hands them over).
  web_tab = "Your home is open in another tab. Tap to go on here.",
  web_failed = "Something went wrong. Please load the page again.",
  web_slow = "This is taking longer than usual. Nothing is changed while you wait. Closing Fuzzbury and opening it again may help.",
}
