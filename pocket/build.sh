#!/bin/bash
# Builds the player for two boards and tries it in the emulator. Runs in Espressif's image, on GitHub's
# machine: .github/workflows/pocket.yml starts it, after `node tools/art.js pack`.
# Everything it makes goes into build/pocket/.
set -euo pipefail
cd "$(dirname "$0")"
out=$(realpath ..)/build/pocket
mkdir -p "$out"

# build <board> <screen> <core tests>: makes <board>-<screen>.bin, which goes to address 0 of a board
build() {
  echo "::group::build $1 $2"
  idf.py -B "$out/work" -DSDKCONFIG="$out/sdkconfig" -DBOARD="$1" -DSCREEN="$2" -DCORE_TESTS="$3" build
  (cd "$out/work" && python -m esptool --chip esp32s3 merge-bin -o "$out/$1-$2.bin" @flash_args)
  echo "::endgroup::"
}

# emulate <board>: until the player says that life goes on, or it breaks; at most 6 minutes
emulate() {
  local log=$out/$1.log flash=$out/$1.flash
  rm -f "$log"
  cp "$out/$1-log.bin" "$flash"
  truncate -s 16M "$flash"
  qemu-system-xtensa -M esp32s3 -m 8M -global driver=ssi_psram,property=is_octal,value=true \
    -global driver=timer.esp32s3.timg,property=wdt_disable,value=true \
    -drive "file=$flash,if=mtd,format=raw" -display none -monitor none -serial "file:$log" &
  local qemu=$!
  for _ in $(seq 360); do
    if grep -qE '^(LIFE|LUA STOPPED|ART STOPPED|abort|Guru)|Rebooting' "$log" 2>/dev/null; then break; fi
    kill -0 $qemu 2>/dev/null || break
    sleep 1
  done
  kill $qemu 2>/dev/null || true
  wait $qemu 2>/dev/null || true
  rm "$flash"
  grep -q '^TESTS 0 failed' "$log" || [ "$2" = OFF ]
  grep -q '^LIFE' "$log"
}

# The emulator works while the next one is built.
build 1.8 log ON
emulate 1.8 ON & first=$!
build 1.75 log OFF
emulate 1.75 OFF & second=$!
build 1.8 amoled OFF
idf.py -B "$out/work" size
idf.py -B "$out/work" size-components
build 1.75 amoled OFF

failed=0
wait $first || failed=1
wait $second || failed=1
for board in 1.8 1.75; do
  echo "===== $board in the emulator"
  tr -d '\r' < "$out/$board.log" | grep -vE '^(=|[0-9a-f]+:[0-9a-f]{4}( .*)?|story: .*)$'
done
ls -l "$out"
exit $failed
