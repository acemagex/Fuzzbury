#!/bin/bash
# Builds Espressif's emulator once more, with plug-ins, which the one in their image leaves out. The same version as
# there. For GitHub's Ubuntu machine, not for a PC. About ten minutes; the workflow keeps the result.
#
#   bash pocket/trial/get-emulator.sh <folder>
set -euo pipefail
to=$1
work=$(mktemp -d)
sudo apt-get update -y -q
sudo apt-get install -y -q --no-install-recommends libgcrypt-dev libglib2.0-dev libpixman-1-dev libfdt-dev ninja-build python3-venv
git -c advice.detachedHead=false clone -q --depth 1 -b esp-develop-9.2.2-20260417 https://github.com/espressif/qemu "$work/qemu"
cd "$work/qemu"
test "$(git rev-parse HEAD)" = 40edccac415693c5130f91c01d84176ae6008566
./configure --target-list=xtensa-softmmu --without-default-features --enable-gcrypt --enable-pixman --enable-plugins \
  --enable-fdt=system --disable-docs > "$work/configure.txt" || { tail -40 "$work/configure.txt"; exit 1; }
grep -iE 'plugin|gcrypt' "$work/configure.txt"
ninja -C build qemu-system-xtensa | tail -3
mkdir -p "$to"
cp build/qemu-system-xtensa include/qemu/qemu-plugin.h pc-bios/esp32s3_rev0_rom.bin "$to"
rm -rf "$work"
ls -l "$to"
