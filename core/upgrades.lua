-- How an older save becomes a newer one. Entry 1 turns version 1 into version 2, and so on;
-- the version of today's saves is one more than there are entries.
--
-- When the lines of a save change: add an entry, never touch an old one, and put a save of the
-- version before into tests/core/saves/.
--
-- An entry gets the lines of the save as raw[kind][id][field] = text, and changes them in place.
-- Example, for a fifth need: for _, p in pairs(raw.pet) do p.warmth = "100000" end

return {}
