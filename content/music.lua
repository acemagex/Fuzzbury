-- A stand-in tune for the radio, made from these lines (love2d/synth.lua). It repeats without a seam.
--
-- Each voice is a row of notes, all of the same length: a letter, maybe # or b, and the octave.
-- "." is a rest, and "-" holds the note before. Every voice has to fill all `beats`.

return {
  tempo = 76, -- beats a minute
  beats = 32,
  voices = {
    { -- the bass
      wave = "triangle", loud = 0.2, notes = 1,
      line = [[
        F2 - . C3  D2 - . A2  Bb1 - . F2  C2 - . G2
        F2 - . C3  D2 - . A2  G2 - . D2   C2 - E2 - ]],
    },
    { -- soft chords, one tone after the other
      wave = "sine", loud = 0.1, notes = 2,
      line = [[
        . A3 C4 E4 . A3 C4 E4  . F3 A3 C4 . F3 A3 C4  . D3 F3 A3 . D3 F3 A3  . E3 G3 Bb3 . E3 G3 Bb3
        . A3 C4 E4 . A3 C4 E4  . F3 A3 C4 . F3 A3 C4  . Bb3 D4 F4 . Bb3 D4 F4  . E3 G3 Bb3 . G3 Bb3 C4 ]],
    },
    { -- the melody
      wave = "triangle", loud = 0.13, notes = 2,
      line = [[
        C5 - A4 - . G4 A4 -  F4 - - - . . . .  D5 - C5 - . A4 G4 -  G4 - - - . . E4 G4
        A4 - C5 - . D5 C5 -  A4 - - - . . F4 A4  Bb4 - A4 - G4 - F4 -  G4 - - - - - . . ]],
    },
  },
}
