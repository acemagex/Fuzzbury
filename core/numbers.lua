-- Every number of a pet's life, in one place. Change them here and nowhere else.
-- All of them are proposals until the author has played with them.
-- Times are whole seconds, shares are whole percent.

local MINUTE = 60
local HOUR = 60 * MINUTE
local DAY = 24 * HOUR

return {
  -- Time is handed in as whole seconds since 1 January 2026 (UTC): Unix time minus this.
  -- Pocket boards hold numbers of 31 bits; counted from here they last until 2094.
  epoch = 1767225600,

  -- `lasts`: from full to empty, if it went that far. `mood`: what a pet is when this need is low.
  needs = {
    { name = "food", lasts = 36 * HOUR, mood = "hungry" },
    { name = "fun", lasts = 30 * HOUR, mood = "bored" },
    { name = "rest", lasts = 48 * HOUR, mood = "sleepy" },
    { name = "clean", lasts = 72 * HOUR, mood = "grubby" },
  },
  floor = 15, -- a need never sinks below this
  start = 70, -- where the needs of a new pet stand

  mood = {
    happy = 60, -- every need is at least this full
    low = 35, -- a need below this gives the pet its mood
    grumpy = 3, -- this many low needs at once make it grumpy
  },

  -- What a player can do. `gives` is a share of the full need.
  -- `always`: welcome at any time. The others are declined while the need is nearly full.
  cares = {
    feed = { need = "food", gives = 35, coins = 2 },
    play = { need = "fun", gives = 35, coins = 3 },
    nap = { need = "rest", gives = 50, coins = 1 },
    wash = { need = "clean", gives = 60, coins = 2 },
    stroke = { need = "fun", gives = 5, coins = 0, always = true },
  },
  enough = 95, -- from here on a pet declines
  wanted = 70, -- care earns coins only below this, so that nobody has to feed a full pet

  poop = {
    shortest = 5 * HOUR,
    longest = 14 * HOUR,
    most = 3, -- never more than this at once
    coins = 1, -- for cleaning one up
  },

  age = {
    adult = 3 * DAY, -- a baby until here
    elder = 28 * DAY, -- an adult until here
    young_again = 3 * DAY, -- as an elder, before it can turn young again
    company = 1 * DAY, -- it grows for this long after each visit, then waits for the player
  },

  idle = {
    shortest = 20,
    longest = 90,
    long_chance = 25, -- every so often it is a long rest instead
    long_shortest = 2 * MINUTE,
    long_longest = 6 * MINUTE,
    loved_chance = 35, -- how often it is the pet's favourite moment
    moments = { "look", "wander", "stretch", "yawn", "doze", "tidy", "hop" },
  },

  -- `pause`: how long it idles, compared with the times above.
  personalities = {
    calm = { pause = 150, loves = "doze" },
    lively = { pause = 70, loves = "hop" },
    curious = { pause = 90, loves = "wander" },
    dreamy = { pause = 120, loves = "look" },
  },
  personality = "calm", -- stands in for one this version doesn't know
}
