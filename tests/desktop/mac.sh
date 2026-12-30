#!/bin/bash
# Starts the app for the Mac twice, on GitHub's Mac (.github/workflows/desktop.yml):
#
#   bash tests/desktop/mac.sh <Fuzzbury-mac.zip> <folder for pictures and notes>
#
# The first start adopts a pet with real clicks, the second one has to find it. Muted.
# It also asks the Mac what it thinks of an app from us that came out of the internet.
set -uo pipefail
zip=$1 out=$2
mkdir -p "$out"
out=$(cd "$out" && pwd)
work=$(mktemp -d)
pets="$HOME/Library/Application Support/fuzzbury"
bad=0
problem() { echo "PROBLEM: $*"; bad=1; }

ditto -x -k "$zip" "$work" # as somebody unpacks it
app=$work/Fuzzbury.app
sw_vers
lipo -archs "$app/Contents/MacOS/Fuzzbury"

echo "--- what this Mac says about it, had it been downloaded"
cp -R "$app" "$work/downloaded.app"
xattr -w com.apple.quarantine "0083;$(printf %x "$(date +%s)");Safari;" "$work/downloaded.app"
spctl --assess --type execute -vv "$work/downloaded.app" 2>&1 | sed "s|$work|...|"
codesign -dv "$app" 2>&1 | grep -E 'Identifier|Signature|flags'

# A click at a place of the window, which counts 960x640 points without its title.
click() {
  perl -e 'alarm 15; exec @ARGV' osascript -l JavaScript - "$1" "$2" << 'END' # a Mac's question would wait forever
function run([x, y]) {
  ObjC.import('CoreGraphics');
  const window = Application('System Events').processes.byName('Fuzzbury').windows[0];
  const [left, top] = window.position(), [, high] = window.size();
  const at = { x: left + Number(x), y: top + high - 640 + Number(y) };
  for (const kind of [$.kCGEventMouseMoved, $.kCGEventLeftMouseDown, $.kCGEventLeftMouseUp]) {
    $.CGEventPost($.kCGHIDEventTap, $.CGEventCreateMouseEvent($(), kind, at, $.kCGMouseButtonLeft));
    delay(0.08);
  }
  return `click at ${at.x},${at.y}; the window is ${window.size()} at ${left},${top}`;
}
END
}
deeds() { cat "$pets"/home-[ab].txt 2> /dev/null | awk '/^copy /{n=0} /^hand .* deeds /{n+=$4; if (n>most) most=n} END{print most+0}'; }

play() { # play <name> <x,y of each click>...
  local name=$1 at
  shift
  echo "--- $name start"
  open -n -W --stdout "$out/$name.txt" --stderr "$out/$name.txt" "$app" --args --mute --seconds 20 --picture &
  for _ in $(seq 40); do grep -q '^\[ready\]' "$out/$name.txt" 2> /dev/null && break; sleep 0.5; done
  sleep 2
  for at in "$@"; do click "${at%,*}" "${at#*,}" || problem "no click"; sleep 1; done
  screencapture -x "$out/$name-screen.png" || true
  wait
  cat "$out/$name.txt"
  mv "$pets/picture.png" "$out/$name.png" || problem "no picture beside the pets"
  echo "deeds on the disk: $(deeds)"
}

play first 880,552 480,500 880,84
had=$(deeds)
[ "$had" -ge 1 ] || problem "no pet was adopted"
play second 480,500
grep -q '^\[home\] fine' "$out/second.txt" || problem "the second start found no home"
[ "$(deeds)" -gt "$had" ] || problem "the home didn't go on"
ls -la "$pets"
exit $bad
