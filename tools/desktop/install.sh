#!/bin/bash
# Fuzzbury for the Raspberry Pi, and for other Linux computers with Debian's software (Debian, Ubuntu, Mint).
# Version: @@version@@
#
# Paste this line into a terminal:
#
#   curl -fsSL @@address@@ | bash
#
# The game goes into your own folder, ~/.local. Only its engine, LÖVE (https://love2d.org/), is installed for the
# whole computer, from the computer's own software source. Paste the line again for a newer version, or to remove
# Fuzzbury.
#
# The game itself is in here too, further down, packed into letters. Nothing runs before the last line has arrived.

program=$HOME/.local/lib/fuzzbury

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

engine_is_here() {
  case $(love --version 2> /dev/null) in "LOVE 11."*) return 0 ;; esac
  return 1
}

get_the_engine() {
  if engine_is_here; then say "1 of 3  The engine: here already"; return; fi
  command -v apt-get > /dev/null || stop "Fuzzbury needs LÖVE 11, and this line can only get it on Debian, Ubuntu and the Raspberry Pi." "Please install \"love\" with this computer's own software program first."
  say "1 of 3  The engine: getting LÖVE, a few MB. This takes a minute."
  local how=() log
  if [ "$(id -u)" != 0 ]; then
    command -v sudo > /dev/null || stop "Installing LÖVE needs the program \"sudo\", which isn't here."
    if ! sudo -n true 2> /dev/null; then
      say "        If it asks for a password, that is the one of this computer." "        You won't see anything while you type. That is normal."
      sudo true || stop "Without the password the engine can't be installed."
    fi
    how=(sudo)
  fi
  log=$(mktemp)
  # Another program may be busy installing, as on the first day of a new computer; so it waits for its turn.
  if ! { "${how[@]}" apt-get -o DPkg::Lock::Timeout=300 update \
      && "${how[@]}" env DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=300 install -y --no-install-recommends love; } > "$log" 2>&1; then
    tail -n 5 "$log" >&2
    rm -f "$log"
    stop "The engine couldn't be installed. Is this computer online?"
  fi
  rm -f "$log"
  engine_is_here || stop "This computer's software source has another LÖVE than Fuzzbury needs: $(love --version 2>&1 | head -n 1)"
}

unpack() { base64 -d > "$program.new/$1" || stop "\"$1\" couldn't be written. Is the disk full?"; }

files() {
@@files@@
}

get_the_game() {
  say "2 of 3  The game"
  rm -rf "$program.new"
  mkdir -p "$program.new" || stop "Nothing can be written into $HOME/.local."
  files
  chmod +x "$program.new/fuzzbury"
  rm -rf "$program"
  mv "$program.new" "$program"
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

  get_the_engine
  get_the_game
  say "3 of 3  The menu and the desktop"
  "$program/fuzzbury" menu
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
    say "This computer has no desktop. On its own keyboard, type:  ~/.local/bin/fuzzbury"
  fi
  say "To get a newer version, or to remove it, paste the same line again. Your pets always stay." ""
}

main "$@" < /dev/null
