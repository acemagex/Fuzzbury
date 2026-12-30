// What the trial has to change in game/ so that it plays right on a board's Lua. Each is a finding for issue 67.
// <file>: [[what stands there, what the trial puts in its place], ...]
'use strict';
module.exports = {
  // "%.0f" rounds on a board: from the middle of July 2026 on, "when" has more than 7 digits, so the check in the first
  // line is wrong and the newest copy counts as broken. core/plain.lua has the right way already.
  'game/saving.lua': [
    ['return function(core, disk, random)\n', 'local digits = require("core.plain").digits\n\nreturn function(core, disk, random)\n'],
    ['return string.format("copy %.0f %.0f %.0f\\n", count, when, (count * 31 + when) % 9973)',
      'return "copy " .. digits(count) .. " " .. digits(when) .. " " .. digits((count * 31 + when) % 9973) .. "\\n"'],
    ['string.format("sent %s %.0f\\n", hand, sent) .. start', '"sent " .. hand .. " " .. digits(sent) .. "\\n" .. start'],
  ],
  // The clock is only there for the breath, so it may begin anew after a hundred breaths, where nobody sees it.
  'game/actor.lua': [
    ['    actor.clock = actor.clock + dt\n',
      '    actor.clock = actor.clock + dt\n    if actor.drawing then actor.clock = actor.clock % (actor.drawing.breath.length * 10) end\n'],
  ],
};
