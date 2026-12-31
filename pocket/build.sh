#!/bin/bash
# Builds the player for two boards. Runs in Espressif's image, on GitHub's machine: .github/workflows/pocket.yml starts
# it, after `node pocket/files.js` and `node pocket/files.js tests`. Everything it makes goes into build/pocket/:
#
#   1.8.bin            for a real board, to address 0
#   1.8-emulator.bin   the same game for the emulator, with stand-ins for screen, touch and sound
#   1.8-tests.bin      the tests in pocket/tests.lua, for the emulator
set -euo pipefail
cd "$(dirname "$0")"
out=$(realpath ..)/build/pocket

build() { # <name> <board> <emulator> <tests>
  echo "::group::build $1"
  idf.py -B "$out/work" -DSDKCONFIG="$out/sdkconfig" -DBOARD="$2" -DEMULATOR="$3" -DTESTS="$4" build
  (cd "$out/work" && python -m esptool --chip esp32s3 merge-bin -o "$out/$1.bin" @flash_args)
  echo "::endgroup::"
}

for board in 1.8 1.75; do
  build "$board-tests" "$board" ON ON
  build "$board-emulator" "$board" ON OFF
  build "$board" "$board" OFF OFF
done
idf.py -B "$out/work" size
idf.py -B "$out/work" size-components
ls -l "$out"
chmod -R a+rwX "$out"
