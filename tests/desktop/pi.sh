#!/bin/bash
# Opens an official Raspberry Pi system on an ARM Linux and lets newcomer.py use Fuzzbury there.
# Meant for GitHub's machine (.github/workflows/desktop.yml):
#
#   sudo bash tests/desktop/pi.sh <trixie|bookworm> <install.sh> <folder for pictures and notes>
#
# It is the very system that people write onto their card, with its own desktop. What isn't there is the Pi:
# its processor, its graphics chip, its sound, its touch screen and its start.
set -euo pipefail
system=$1 installer=$(realpath "$2") out=$(realpath -m "$3")
here=$(realpath "$(dirname "$0")")
at=https://downloads.raspberrypi.com
case $system in
  trixie) # the system of today
    image=$at/raspios_arm64/images/raspios_arm64-2026-12-24/2026-12-24-raspios-trixie-arm64.img.xz
    sum=c41ddb690dc64454da76f1f2bd0995f193009a237b2e778251926c5c9b1ebe29 ;;
  bookworm) # the one before
    image=$at/raspios_oldstable_arm64/images/raspios_oldstable_arm64-2026-12-30/2026-12-30-raspios-bookworm-arm64.img.xz
    sum=23b872aef70b97da2cd7a8aa13a3ed80b7bbeba8af3979090750815ba5705c1b ;;
  *) echo "which system?"; exit 2 ;;
esac
step() { echo "== $* (after $SECONDS s)"; }

mkdir -p "$out"
work=$(mktemp -d)
cd "$work"
df -h .
step "fetch the system"
curl -fsS "$image" -o card.img.xz
echo "$sum  card.img.xz" | sha256sum --check
step "unpack it"
xz -d -T0 card.img.xz
truncate -s +2G card.img # as a real card would have room to spare
echo ', +' | sfdisk --quiet --no-reread -N 2 card.img
card=$(losetup --find --show --partscan card.img)
until [ -e "${card}p2" ]; do sleep 0.2; done
e2fsck -fp "${card}p2" || [ $? = 1 ]
resize2fs "${card}p2"

step "open it"
pi=$work/pi
mkdir "$pi"
mount "${card}p2" "$pi"
mount "${card}p1" "$pi/boot/firmware"
mount -t proc proc "$pi/proc" # newcomer.py gets another one, below
mount --rbind /sys "$pi/sys"
mount --rbind /dev "$pi/dev"
mount -t tmpfs tmpfs "$pi/run"
mount -t tmpfs -o mode=1777 tmpfs "$pi/tmp"
cp --remove-destination "$(realpath /etc/resolv.conf)" "$pi/etc/resolv.conf"
echo "127.0.1.1 $(hostname)" >> "$pi/etc/hosts"
# What the very first start does: it gives the computer a number, and asks for a user.
chroot "$pi" systemd-machine-id-setup
rm -f "$pi/etc/xdg/autostart/piwiz.desktop"
# A number that nobody has out here: newcomer.py ends all programs of this user, and GitHub's own has 1001.
chroot "$pi" useradd --uid 4747 --create-home --shell /bin/bash --groups sudo,video,audio,input,render,users friend
echo friend:secret | chroot "$pi" chpasswd

# The one thing added to the system: xdotool tells the test where a window is.
chroot "$pi" apt-get -qq update
chroot "$pi" env DEBIAN_FRONTEND=noninteractive apt-get -qq install -y --no-install-recommends xdotool > /dev/null
rm -rf "$pi"/var/lib/apt/lists/* # as on a fresh card

step "serve the installer"
mkdir served "$pi/test"
cp "$installer" served/pi
(cd served && exec python3 -m http.server --bind 127.0.0.1 8000 > /dev/null 2>&1) &
cp "$here/newcomer.py" "$pi/test/"

step "use it"
result=0
# In a process space of its own it can neither see nor end anything out here, and nothing outlives it.
timeout --kill-after=10 480 unshare --pid --fork --kill-child --mount-proc="$pi/proc" \
  chroot "$pi" env -i PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin LANG=en_GB.UTF-8 \
  python3 -u /test/newcomer.py "$system" "curl -fsSL http://127.0.0.1:8000/pi | bash" || result=$?
cp -r "$pi"/test/out/. "$out/"
chmod -R a+rX "$out"
step "done with $result"
exit $result
