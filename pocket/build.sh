#!/bin/bash
# Builds the player and tries it in the emulator. Runs in Espressif's image, on GitHub's machine:
# .github/workflows/pocket.yml starts it. Everything it makes goes into build/pocket/.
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

# emulate <board>: until the program says END, at most 10 minutes
emulate() {
  local log=$out/$1.log
  rm -f "$log"
  cp "$out/$1-log.bin" "$out/flash.bin"
  truncate -s 16M "$out/flash.bin"
  qemu-system-xtensa -M esp32s3 -m 8M -global driver=ssi_psram,property=is_octal,value=true \
    -global driver=timer.esp32s3.timg,property=wdt_disable,value=true \
    -drive "file=$out/flash.bin,if=mtd,format=raw" -display none -monitor none -serial "file:$log" &
  local qemu=$!
  for _ in $(seq 600); do
    if grep -qE '^(END|LUA STOPPED|abort|Guru)|Rebooting' "$log" 2>/dev/null; then break; fi
    kill -0 $qemu 2>/dev/null || break
    sleep 1
  done
  kill $qemu 2>/dev/null || true
  wait $qemu 2>/dev/null || true
  rm "$out/flash.bin"
  grep -vE '^(=|[0-9a-f]+:[0-9a-f]{4}( |.?$))' "$log" # all but the picture
  grep -q '^END' "$log"
}

build 1.8 log ON
emulate 1.8
build 1.75 log OFF
emulate 1.75
build 1.8 amoled OFF
idf.py -B "$out/work" size
idf.py -B "$out/work" size-components
build 1.75 amoled OFF
ls -l "$out"
