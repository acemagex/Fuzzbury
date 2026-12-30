#!/bin/sh
# Fuzzbury on a Raspberry Pi or another Linux. install.sh puts this file beside the game, and /usr/local/bin/fuzzbury
# leads to it.
#
#   fuzzbury                     plays
#   fuzzbury icon                puts the icon on this user's desktop
#   fuzzbury autostart on|off    starts it by itself after the desktop has come up, or no longer
#   fuzzbury remove              takes the program away. The pets stay where they are

program=/usr/local/lib/fuzzbury
menu=/usr/local/share/applications/fuzzbury.desktop
pets=${XDG_DATA_HOME:-$HOME/.local/share}/fuzzbury # LÖVE picks this folder, for a finished program that conf.lua calls "fuzzbury"
autostart=${XDG_CONFIG_HOME:-$HOME/.config}/autostart/fuzzbury.desktop
desktop=$(xdg-user-dir DESKTOP 2> /dev/null)
if [ -z "$desktop" ] || [ "$desktop" = "$HOME" ]; then desktop=$HOME/Desktop; fi
icon=$desktop/fuzzbury.desktop

# Puts a finished file in its place. The file manager looks the moment a file appears, and would go on showing
# "fuzzbury.desktop" as the icon's name if it met an empty one.
place() {
  new=$HOME/.fuzzbury.new
  cat > "$new"
  chmod "$1" "$new"
  mv "$new" "$2"
}

case ${1:-} in
  icon)
    if [ ! -d "$desktop" ]; then exit; fi
    if command -v pcmanfm > /dev/null; then
      # What the Raspberry Pi's own "Add to desktop" writes. Its file manager starts what such a link leads to without
      # a question only if it is installed for the whole computer; that is why the menu entry isn't in the user's folder.
      place 644 "$icon" << END
[Desktop Entry]
Type=Link
Name=Fuzzbury
Icon=$program/icon.png
URL=$menu
END
    else
      # Other desktops start an entry only if it may be run, and some want to be told that it is trusted.
      place 755 "$icon" < "$menu"
      gio set "$icon" metadata::trusted true 2> /dev/null || true
    fi
    ;;
  autostart)
    if [ "${2:-}" = on ]; then
      mkdir -p "$(dirname "$autostart")"
      place 644 "$autostart" < "$menu"
    else
      rm -f "$autostart"
    fi
    ;;
  autostarts) [ -e "$autostart" ] ;;
  remove)
    if [ "$(id -u)" = 0 ]; then
      rm -rf "$program" "$menu" /usr/local/bin/fuzzbury
    else
      sudo -n true 2> /dev/null || echo "If it asks for a password, that is the one of this computer. You won't see anything while you type."
      sudo rm -rf "$program" "$menu" /usr/local/bin/fuzzbury || exit
    fi
    rm -f "$icon" "$autostart"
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
