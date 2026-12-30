#!/bin/bash
# The installer on computers without a desktop, and with nobody at the keyboard to answer a question:
#
#   bash tests/desktop/older.sh <install.sh> <folder for pictures and notes>
#
#   Debian 12       has LÖVE 11.4, the oldest that Fuzzbury runs on. A picture of the game shows that it does
#   Ubuntu 22.04    has LÖVE 11.3, with which it crashes. The installer has to say so and install nothing
set -euo pipefail
mkdir -p "$2"
here=(docker run --rm -i -v "$(realpath "$1"):/pi:ro" -v "$(realpath "$2"):/out")

"${here[@]}" debian:12 bash -euo pipefail << 'END'
{ apt-get update; DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends xvfb xauth; } > /dev/null 2>&1
bash < /pi
love --version
xvfb-run -a -s '-screen 0 1280x720x24' fuzzbury --mute --seconds 20 --picture 2>&1 | grep -v ALSA | tee /out/older.txt
grep -q '^\[ready\]' /out/older.txt
install -m 644 ~/.local/share/fuzzbury/picture.png /out/older.png
fuzzbury remove
test ! -e /usr/local/bin/fuzzbury
test -d ~/.local/share/fuzzbury
END

"${here[@]}" ubuntu:22.04 bash -uo pipefail << 'END'
if bash < /pi; then echo "it installed something that can't run"; exit 1; fi
test ! -e /usr/games/love -a ! -e /usr/bin/love -a ! -e /usr/local/bin/fuzzbury
END
