-- The rules of Fuzzbury: plain Lua that draws nothing, plays nothing, and is told the time.
-- This is the only file that loads others, since each platform does that in its own way:
-- Roblox needs one of its own in its place. How to use it: knowledge/technical/architecture.md.

local plain = require("core.plain")
local numbers = require("core.numbers")
local upgrades = require("core.upgrades")(plain)
local pet = require("core.pet")(numbers, plain)
local household = require("core.household")(numbers, plain, pet)
local save = require("core.save")(numbers, plain, pet, household, upgrades)

return { numbers = numbers, pet = pet, household = household, save = save, plain = plain }
