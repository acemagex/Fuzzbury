#!/bin/bash
# Builds the trial for issue 68, twice: "all" for memory, the days and the pictures, and "work" for counting with the
# plug-in. Runs in Espressif's image on GitHub's machine, after `node tools/art.js pack` and
# `node pocket/trial/gather.js compile`. Everything goes into build/trial/. Then emulate.sh runs them.
set -euo pipefail
cd "$(dirname "$0")"
out=$(realpath ../..)/build/trial

build() { # <name> <ONLY_WORK>
  echo "::group::build $1"
  idf.py -B "$out/work" -DSDKCONFIG="$out/sdkconfig" -DONLY_WORK="$2" build
  (cd "$out/work" && python -m esptool --chip esp32s3 merge-bin -o "$out/$1.flash" @flash_args)
  truncate -s 16M "$out/$1.flash"
  xtensa-esp32s3-elf-nm "$out/work/fuzzbury-trial.elf" > "$out/$1.names"
  echo "::endgroup::"
}
build all OFF
ls -l "$out/work/fuzzbury-trial.bin"
idf.py -B "$out/work" size-components | grep -E 'Archive|liblua|libmain|Total' || true
build work ON
chmod -R a+rwX "$out"
