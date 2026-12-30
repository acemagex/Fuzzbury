#!/bin/bash
# Runs what build.sh made in the emulator that get-emulator.sh built, on GitHub's machine:
#
#   bash pocket/trial/emulate.sh <folder of the emulator> all|work [seconds]
#
# "work" goes with the plug-in work.c, whose sums end up in build/trial/sums.txt.
set -euo pipefail
emulator=$1 name=$2
out=$(realpath "$(dirname "$0")/../..")/build/trial
log=$out/$name.log
address() { echo "0x$(grep -E " $1\$" "$out/$name.names" | cut -d' ' -f1)"; }

plugin=()
if [ "$name" = work ]; then
  # shellcheck disable=SC2046
  gcc -O2 -Wall -Werror=implicit -shared -fPIC -I"$emulator" $(pkg-config --cflags glib-2.0) -o "$out/libwork.so" "$(dirname "$0")/work.c"
  plugin=(-plugin "$out/libwork.so,mark=$(address trial_mark),outside=$(address _rodata_reserved_end),names=$out/$name.names,to=$out/sums.txt")
  echo "${plugin[1]}"
fi

rm -f "$log"
"$emulator/qemu-system-xtensa" -L "$emulator" -M esp32s3 -m 8M \
  -global driver=ssi_psram,property=is_octal,value=true -global driver=timer.esp32s3.timg,property=wdt_disable,value=true \
  "${plugin[@]}" -drive "file=$out/$name.flash,if=mtd,format=raw" -display none -monitor none -serial "file:$log" &
qemu=$!
for second in $(seq "${3:-420}"); do
  if grep -qaE '^(TRIAL over|LUA STOPPED|ART STOPPED|abort|assert|Guru)|Rebooting' "$log" 2>/dev/null; then break; fi
  kill -0 $qemu 2>/dev/null || break
  sleep 1
done
kill $qemu 2>/dev/null || true
wait $qemu 2>/dev/null || true
echo "$name: the emulator ran for $second seconds"
tr -d '\r' < "$log" | grep -avE '^(=|[0-9a-f]+:[0-9a-f]{4}( .*)?)$'
grep -qa '^TRIAL over' "$log"
