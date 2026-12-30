#!/bin/bash
# Builds the trial for issue 68 and runs it in the emulator, which counts each step of the processor (-icount):
# one step is one nanosecond of its time. Runs in Espressif's image on GitHub's machine, after
# `node tools/art.js pack` and `node pocket/trial/gather.js`. Everything goes into build/trial/.
set -euo pipefail
cd "$(dirname "$0")"
out=$(realpath ../..)/build/trial

echo "::group::build"
idf.py -B "$out/work" -DSDKCONFIG="$out/sdkconfig" build
idf.py -B "$out/work" size-components
echo "::endgroup::"
(cd "$out/work" && python -m esptool --chip esp32s3 merge-bin -o "$out/flash" @flash_args)
truncate -s 16M "$out/flash"

qemu-system-xtensa --version
qemu-system-xtensa -plugin help 2>&1 | head -3 || true

log=$out/emulator.log
rm -f "$log"
qemu-system-xtensa -M esp32s3 -m 8M -icount shift=0,sleep=off -global driver=ssi_psram,property=is_octal,value=true \
  -global driver=timer.esp32s3.timg,property=wdt_disable,value=true \
  -drive "file=$out/flash,if=mtd,format=raw" -display none -monitor none -serial "file:$log" &
qemu=$!
for second in $(seq "${1:-480}"); do
  if grep -qE '^(TRIAL over|LUA STOPPED|ART STOPPED|abort|assert|Guru)|Rebooting' "$log" 2>/dev/null; then break; fi
  kill -0 $qemu 2>/dev/null || break
  sleep 1
done
kill $qemu 2>/dev/null || true
wait $qemu 2>/dev/null || true
rm "$out/flash"
echo "the emulator ran for $second seconds"
tr -d '\r' < "$log" | grep -vE '^(=|[0-9a-f]+:[0-9a-f]{4}( .*)?)$'
grep -q '^TRIAL over' "$log"
