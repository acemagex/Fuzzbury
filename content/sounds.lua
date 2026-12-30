-- Stand-in sounds, made from these lines when the game starts (love2d/synth.lua), or as files (tools/sounds.js).
--
-- A sound is a list of tones: { wave, from, to, seconds, loud, after }. A tone slides from one pitch
-- to another (in hertz) and fades out; `after` is when it starts. Waves: sine, triangle, square, noise.

return {
  tap = { { "triangle", 700, 760, 0.05, 0.25 } },
  coin = { { "square", 988, 988, 0.07, 0.12 }, { "square", 1319, 1319, 0.22, 0.12, 0.07 } },
  poop = { { "sine", 260, 120, 0.16, 0.4 } },
  clean = { { "noise", 2600, 900, 0.12, 0.18 }, { "noise", 2200, 800, 0.14, 0.18, 0.13 } },

  soft = { { "sine", 520, 560, 0.09, 0.14 } },
  step = { { "noise", 700, 400, 0.04, 0.14 } },
  hop = { { "triangle", 330, 620, 0.12, 0.28 } },
  stretch = { { "sine", 300, 420, 0.4, 0.2 } },
  yawn = { { "sine", 460, 260, 0.6, 0.24 } },
  doze = { { "sine", 180, 150, 0.7, 0.16 } },
  tidy = { { "noise", 1500, 1200, 0.07, 0.1 }, { "noise", 1500, 1200, 0.07, 0.1, 0.16 }, { "noise", 1500, 1200, 0.07, 0.1, 0.32 } },

  munch = {
    { "noise", 1100, 500, 0.09, 0.24 }, { "noise", 1000, 450, 0.09, 0.24, 0.28 }, { "noise", 1100, 500, 0.09, 0.24, 0.56 },
    { "triangle", 520, 700, 0.12, 0.25, 0.9 },
  },
  play = { { "triangle", 440, 660, 0.1, 0.3 }, { "triangle", 554, 831, 0.1, 0.3, 0.14 }, { "triangle", 659, 988, 0.16, 0.3, 0.28 } },
  wash = { { "noise", 3000, 1800, 0.3, 0.16 }, { "sine", 700, 1100, 0.08, 0.2, 0.2 }, { "sine", 900, 1400, 0.08, 0.2, 0.4 }, { "sine", 1100, 1700, 0.08, 0.2, 0.6 } },
  hello = { { "triangle", 523, 523, 0.12, 0.3 }, { "triangle", 659, 659, 0.12, 0.3, 0.12 }, { "triangle", 784, 784, 0.3, 0.3, 0.24 } },
  no = { { "triangle", 330, 300, 0.1, 0.25 }, { "triangle", 294, 262, 0.16, 0.25, 0.14 } },
  young = {
    { "sine", 392, 784, 0.5, 0.25 }, { "sine", 523, 1046, 0.5, 0.25, 0.4 }, { "sine", 659, 1318, 0.6, 0.25, 0.8 },
    { "triangle", 1046, 1046, 0.6, 0.25, 1.5 },
  },
}
