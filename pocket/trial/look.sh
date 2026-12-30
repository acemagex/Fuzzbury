#!/bin/bash
# ONLY FOR ISSUE 68, never on main: look.lua on the emulated boards, with the plug-in that counts work. For GitHub's machine.
#
#   bash pocket/trial/look.sh prepare              changes this checkout, so that the tests' place is taken by look.lua
#   bash pocket/trial/look.sh build                in Espressif's image, after `node pocket/files.js tests`
#   bash pocket/trial/look.sh run <emulator>       the emulator of get-emulator.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
out=$PWD/build/look
mkdir -p "$out"

case $1 in
prepare)
  cp pocket/trial/look.lua pocket/tests.lua
  sed -i 's/{ "clock", on_clock }/&, { "slot", on_slot }, { "report", on_report }/; s|^void tests_run|#include "../trial/marks.h"\n&|' pocket/main/tests.c
  # What the emulator's screen costs is not what a real one costs: it isn't counted.
  sed -i 's|^void screen_send(.*{ \(memcpy.*;\) }$|extern volatile uint32_t trial_mark;\nvoid screen_send(int y, int rows, const uint16_t *pixels)\n{\n    trial_mark = 4;\n    \1\n    trial_mark = 5;\n}|' pocket/main/emulator.c
  printf 'CONFIG_FREERTOS_UNICORE=y\nCONFIG_ESP_INT_WDT=n\n' >> pocket/sdkconfig.defaults # the plug-in counts one core
  git diff --stat
  grep -c trial_mark pocket/main/emulator.c pocket/trial/marks.h
  ;;
build)
  cd pocket
  for board in 1.8 1.75; do
    idf.py -B "$out/work" -DSDKCONFIG="$out/sdkconfig" -DBOARD=$board -DEMULATOR=ON -DTESTS=ON build
    (cd "$out/work" && python -m esptool --chip esp32s3 merge-bin -o "$out/$board.flash" @flash_args)
    truncate -s 16M "$out/$board.flash"
    xtensa-esp32s3-elf-nm "$out/work/fuzzbury-pocket.elf" > "$out/$board.names"
  done
  chmod -R a+rwX "$out"
  ;;
run)
  # shellcheck disable=SC2046
  gcc -O2 -Wall -Werror=implicit -shared -fPIC -I"$2" $(pkg-config --cflags glib-2.0) -o "$out/libwork.so" pocket/trial/work.c
  for board in 1.8 1.75; do
    address() { echo "0x$(grep -E " $1\$" "$out/$board.names" | cut -d' ' -f1)"; }
    log=$out/$board.log
    "$2/qemu-system-xtensa" -L "$2" -M esp32s3 -m 8M \
      -global driver=ssi_psram,property=is_octal,value=true -global driver=timer.esp32s3.timg,property=wdt_disable,value=true \
      -plugin "$out/libwork.so,mark=$(address trial_mark),outside=$(address _rodata_reserved_end),names=$out/$board.names,to=$out/$board.sums.txt" \
      -drive "file=$out/$board.flash,if=mtd,format=raw" -display none -monitor none -serial "file:$log" &
    qemu=$!
    for second in $(seq 600); do
      if grep -qaE '^(TESTS over|LUA STOPPED|abort|assert|Guru)|Rebooting' "$log" 2>/dev/null; then break; fi
      kill -0 $qemu 2>/dev/null || break
      sleep 1
    done
    kill $qemu 2>/dev/null || true
    wait $qemu 2>/dev/null || true
    echo "===== $board: $second seconds"
    tr -d '\r' < "$log" | grep -aE '^(MEMORY|BREATH|LUA STOPPED|TESTS|WORK)|stopped|error' || true
    node pocket/trial/sums.js "$log" "$out/$board.sums.txt" | tee "$out/$board.work.txt"
    grep -a FUNCTION "$out/$board.sums.txt" | awk '{ n[$3] += $2 } END { for (f in n) print n[f], f }' | sort -rn | head -12
    grep -qa '^TESTS over' "$log"
  done
  ;;
esac
