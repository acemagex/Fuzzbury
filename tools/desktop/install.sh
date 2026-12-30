#!/bin/bash
# Fuzzbury for the Raspberry Pi, and for other Linux computers with Debian's software (Debian, Ubuntu, Mint).
# Version: @@version@@
#
# Paste this line into a terminal:
#
#   curl -fsSL @@address@@ | bash
#
# It installs the game's engine, LÖVE (https://love2d.org/), from the computer's own software source, and the game into
# /usr/local/lib/fuzzbury. Your pets live in your own folder, ~/.local/share/fuzzbury. Paste the line again for a newer
# version, or to remove Fuzzbury.
#
# The game itself is in here too, further down, packed into letters. Nothing runs before the last line has arrived.

program=/usr/local/lib/fuzzbury

say() { printf '%s\n' "$@"; }
stop() { say "" "$@" "Nothing is broken. You can paste the line again whenever you like." >&2; exit 1; }

# Questions go to the keyboard itself, because this script comes in where a program usually listens.
# Gives what was typed, or nothing if there is no keyboard.
ask() {
  local answer=
  if (: < /dev/tty) 2> /dev/null; then
    printf '%s ' "$1" > /dev/tty
    read -r answer < /dev/tty || answer=
  fi
  printf '%s' "$answer"
}

# Runs something as the computer's keeper, who alone may install programs.
keeper() { if [ "$(id -u)" = 0 ]; then "$@"; else sudo "$@"; fi; }

ask_the_keeper() {
  if [ "$(id -u)" = 0 ]; then return; fi
  command -v sudo > /dev/null || stop "Installing a program needs \"sudo\", which isn't here."
  if ! sudo -n true 2> /dev/null; then
    say "Installing needs this computer's password. You won't see anything while you type it. That is normal."
    sudo true || stop "Without the password nothing can be installed."
    say ""
  fi
}

# With LÖVE 11.3 the game crashes within seconds, tried on a 64-bit ARM Linux.
good_engine() { case $1 in 11.[4-9]*) return 0 ;; *) return 1 ;; esac; }

engine_is_here() { good_engine "$(love --version 2> /dev/null | sed -n 's/^LOVE //p')"; }

no_engine() { stop "Fuzzbury needs LÖVE 11.4 or 11.5, and this computer's software source has $1." "A newer system brings it. For a Raspberry Pi: https://www.raspberrypi.com/software/"; }

# Shows what a program said only if it failed.
quietly() {
  local log
  log=$(mktemp)
  if ! "$@" > "$log" 2>&1; then
    tail -n 5 "$log" >&2
    rm -f "$log"
    return 1
  fi
  rm -f "$log"
}

get_the_engine() {
  if engine_is_here; then say "1 of 3  The engine: here already"; return; fi
  command -v apt-get > /dev/null || stop "Fuzzbury needs LÖVE 11, and this line can only get it on Debian, Ubuntu and the Raspberry Pi." "Please install \"love\" with this computer's own software program first."
  say "1 of 3  The engine: getting LÖVE, a few MB. This takes a minute."
  # Another program may be busy installing, as on the first day of a new computer; so it waits for its turn.
  local found apt=(apt-get -o DPkg::Lock::Timeout=300)
  quietly keeper "${apt[@]}" update || stop "The computer's software source can't be reached. Is this computer online?"
  found=$(LC_ALL=C apt-cache policy love | sed -n 's/^ *Candidate: //p')
  if ! good_engine "$found"; then no_engine "${found:-none}"; fi
  quietly keeper env DEBIAN_FRONTEND=noninteractive "${apt[@]}" install -y --no-install-recommends love || stop "The engine couldn't be installed."
  engine_is_here || no_engine "$(love --version 2>&1 | head -n 1)"
}

unpack() { base64 -d > "$new/$1" || stop "\"$1\" couldn't be written. Is the disk full?"; }

files() {
@@files@@
}

get_the_game() {
  say "2 of 3  The game"
  new=$(mktemp -d) || stop "Nothing can be written. Is the disk full?"
  files
  # The old version goes only when the new one is there.
  keeper sh -e -c '
    rm -rf "$2.new"
    mkdir -p "$2.new" /usr/local/bin /usr/local/share/applications
    cp "$1"/* "$2.new"
    chmod 755 "$2.new" "$2.new/fuzzbury"
    chmod 644 "$2.new/fuzzbury.love" "$2.new/icon.png" "$2.new/fuzzbury.desktop"
    rm -rf "$2"
    mv "$2.new" "$2"
    ln -sf "$2/fuzzbury" /usr/local/bin/fuzzbury
    mv "$2/fuzzbury.desktop" /usr/local/share/applications/fuzzbury.desktop
    # The menu only watches folders that were there when the desktop started, and that one may be new. This makes it
    # look at all of them again.
    if [ -d /usr/share/applications ]; then touch /usr/share/applications; fi
  ' sh "$new" "$program" || stop "The game couldn't be installed. Is the disk full?"
  rm -rf "$new"
}

main() {
  if [ "$(uname -s)" != Linux ]; then stop "This line is for a Raspberry Pi or another Linux computer."; fi
  if [ "$(id -u)" = 0 ] && [ -n "${SUDO_USER:-}" ]; then stop "Please paste the line just as it is, without \"sudo\". Otherwise your pet would live with the computer's keeper, not with you."; fi

  say "" "Fuzzbury, a cozy pet game" ""
  if [ -x "$program/fuzzbury" ]; then
    say "Fuzzbury is on this computer already."
    case $(ask 'Press Enter for the newest version, or type "remove" and Enter to take it away:') in
      [Rr]emove | '"remove"') say ""; "$program/fuzzbury" remove; exit ;;
    esac
    say ""
  fi

  ask_the_keeper
  get_the_engine
  get_the_game
  say "3 of 3  The icon on the desktop"
  "$program/fuzzbury" icon
  say ""

  local has_desktop=
  if [ -d /usr/share/wayland-sessions ] || [ -d /usr/share/xsessions ]; then
    has_desktop=yes
    local wanted=n question="Should Fuzzbury start by itself whenever this computer starts? Type y or n, then Enter:"
    if "$program/fuzzbury" autostarts; then
      wanted=y
      question="Fuzzbury starts by itself whenever this computer starts. Keep it so? Type y or n, then Enter:"
    fi
    case $(ask "$question") in [Yy]*) wanted=y ;; [Nn]*) wanted=n ;; esac
    if [ "$wanted" = y ]; then "$program/fuzzbury" autostart on; else "$program/fuzzbury" autostart off; fi
  fi

  say "" "Done!"
  if [ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ]; then
    say "Fuzzbury is opening now. Next time you find it on the desktop, and in the menu under Games."
    trap '' HUP # a terminal that closes this very moment must not take the game along
    setsid "$program/fuzzbury" > /dev/null 2>&1 < /dev/null &
  elif [ -n "$has_desktop" ]; then
    say "On this computer's own screen you find Fuzzbury on the desktop, and in the menu under Games."
  else
    say "This computer has no desktop. On its own keyboard, type:  fuzzbury"
  fi
  say "To get a newer version, or to remove it, paste the same line again. Your pets always stay." ""
}

main "$@" < /dev/null
