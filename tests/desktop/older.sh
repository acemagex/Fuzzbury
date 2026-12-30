#!/bin/bash
# The oldest LÖVE that the installer takes (11.3, in Ubuntu 22.04), on a computer without a desktop, and with nobody
# at the keyboard to answer a question:
#
#   bash tests/desktop/older.sh <install.sh> <folder for pictures and notes>
set -euo pipefail
mkdir -p "$2"
docker run --rm -i -v "$(realpath "$1"):/pi:ro" -v "$(realpath "$2"):/out" ubuntu:22.04 bash -euo pipefail << 'END'
export DEBIAN_FRONTEND=noninteractive
rm -f /etc/dpkg/dpkg.cfg.d/excludes # this image leaves out manual pages, and LÖVE's package can't do without its own
{ apt-get update; apt-get install -y --no-install-recommends xvfb xauth; } > /dev/null 2>&1
bash < /pi
love --version
xvfb-run -a -s '-screen 0 1280x720x24' fuzzbury --mute --seconds 6 --picture 2>&1 | grep -v ALSA | tee /out/older.txt
grep -q '^\[ready\]' /out/older.txt
cp ~/.local/share/fuzzbury/picture.png /out/older.png
fuzzbury remove
test ! -e /usr/local/bin/fuzzbury -a -d ~/.local/share/fuzzbury
END
