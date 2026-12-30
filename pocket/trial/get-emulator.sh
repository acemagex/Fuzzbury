#!/bin/bash
# Builds Espressif's emulator once more, with plug-ins, which the one in their image leaves out. The same version as
# there, and their options, without a window and a network. For GitHub's Ubuntu machine, not for a PC. The workflow
# keeps the result.
#
#   bash pocket/trial/get-emulator.sh <folder>
set -euo pipefail
to=$1
work=$(mktemp -d)
sudo apt-get update -y -q > /dev/null
sudo apt-get install -y -q --no-install-recommends libgcrypt-dev libglib2.0-dev libpixman-1-dev ninja-build python3-venv > /dev/null
git -c advice.detachedHead=false clone -q --depth 1 -b esp-develop-9.2.2-20260417 https://github.com/espressif/qemu "$work/qemu"
cd "$work/qemu"
test "$(git rev-parse HEAD)" = 40edccac415693c5130f91c01d84176ae6008566
# In a git checkout every warning is an error, and Ubuntu's compiler warns about more than Espressif's: hence no-werror.
./configure --target-list=xtensa-softmmu --without-default-features --enable-gcrypt --enable-pixman --enable-plugins \
  --disable-werror > "$work/configure.txt" 2>&1 || { tail -40 "$work/configure.txt"; exit 1; }
grep -iE 'plugin|gcrypt' "$work/configure.txt"
ninja -C build -k 0 qemu-system-xtensa > "$work/ninja.txt" 2>&1 || { grep -A25 -E '^FAILED|error:' "$work/ninja.txt" | head -150; exit 1; }
mkdir -p "$to"
cp build/qemu-system-xtensa include/qemu/qemu-plugin.h pc-bios/esp32s3_rev0_rom.bin "$to"
rm -rf "$work"
ls -l "$to"
