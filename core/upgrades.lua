-- How an older save becomes a newer one. Entry 1 turns version 1 into version 2, and so on;
-- the version of today's saves is one more than there are entries.
--
-- When the lines of a save change: add an entry, never touch an old one, and put a save of the
-- version before into tests/core/saves/.
--
-- An entry gets the lines of the save as raw[kind][id][field] = text, and changes them in place.
-- Example, for a fifth need: for _, p in pairs(raw.pet) do p.warmth = "100000" end

return function(plain)
  return {
    -- Version 1 had one number for all forgiven debts, and didn't say whose. All hands together stand for
    -- the homes in it: two copies of one home always share a hand, and separate homes never do.
    function(raw)
      local all = raw.purse.all
      raw.purse.all = nil
      if next(raw.hand) then raw.purse[table.concat(plain.keys(raw.hand), "+")] = all end
    end,
  }
end
