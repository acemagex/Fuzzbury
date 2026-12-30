#!/bin/sh
# Fuzzbury on a Raspberry Pi or another Linux. install.sh puts this file beside the game.
#
#   fuzzbury                     plays
#   fuzzbury autostart on|off    starts it by itself after the desktop has come up, or no longer
#   fuzzbury remove              takes the program away. The pets stay where they are
#
# Everything lies in the user's own folder; nothing here needs a password.

program=$(dirname "$(readlink -f "$0")")
data=${XDG_DATA_HOME:-$HOME/.local/share}
pets=$data/fuzzbury # LÖVE picks this folder, for a finished program that conf.lua calls "fuzzbury"
menu=$data/applications/fuzzbury.desktop
autostart=${XDG_CONFIG_HOME:-$HOME/.config}/autostart/fuzzbury.desktop
desktop=$(xdg-user-dir DESKTOP 2> /dev/null)
if [ -z "$desktop" ] || [ "$desktop" = "$HOME" ]; then desktop=$HOME/Desktop; fi

entry() {
  cat << END
[Desktop Entry]
Type=Application
Name=Fuzzbury
Comment=A cozy home for a pet
Exec="$program/fuzzbury"
Icon=$program/icon.png
Terminal=false
Categories=Game;
StartupWMClass=fuzzbury
END
}

link() {
  cat << END
[Desktop Entry]
Type=Link
Name=Fuzzbury
Icon=$program/icon.png
URL=$menu
END
}

# Puts a finished file in its place. The file manager looks the moment a file appears, and would go on showing
# "fuzzbury.desktop" as the icon's name if it met an empty one.
place() {
  cat > "$program/new.desktop"
  chmod "$1" "$program/new.desktop"
  mv "$program/new.desktop" "$2"
}

case ${1:-} in
  menu)
    mkdir -p "$(dirname "$menu")" "$HOME/.local/bin"
    entry | place 644 "$menu"
    ln -sf "$program/fuzzbury" "$HOME/.local/bin/fuzzbury"
    if [ -d "$desktop" ]; then
      if command -v pcmanfm-pi > /dev/null || command -v pcmanfm > /dev/null; then
        # What the Raspberry Pi's own "Add to desktop" writes. A copy of the entry that may be run would make
        # the file manager ask at every double click what to do with it.
        link | place 644 "$desktop/fuzzbury.desktop"
      else
        # Other desktops start an entry only if it may be run, and some want to be told that it is trusted.
        entry | place 755 "$desktop/fuzzbury.desktop"
        gio set "$desktop/fuzzbury.desktop" metadata::trusted true 2> /dev/null || true
      fi
    fi
    ;;
  autostart)
    if [ "${2:-}" = on ]; then
      mkdir -p "$(dirname "$autostart")"
      entry | place 644 "$autostart"
    else
      rm -f "$autostart"
    fi
    ;;
  autostarts) [ -e "$autostart" ] ;;
  remove)
    rm -f "$menu" "$autostart" "$desktop/fuzzbury.desktop" "$HOME/.local/bin/fuzzbury"
    if [ -f "$program/fuzzbury.love" ]; then rm -rf "$program"; fi
    echo "Fuzzbury is gone from this computer. Your pets are still here, in case you come back:"
    echo "  $pets"
    ;;
  *)
    # The name by which the desktop finds our icon for the window.
    export SDL_VIDEO_X11_WMCLASS=fuzzbury SDL_VIDEO_WAYLAND_WMCLASS=fuzzbury
    # Without --fused LÖVE would keep the pets in another folder.
    exec love --fused "$program/fuzzbury.love" "$@"
    ;;
esac
