# Gets the Luas that GitHub tests core/ on, besides LuaJIT. For a Linux machine of GitHub's, not for a PC.
#
#   bash tools/get-luas.sh <folder>
#
# To change a version, change its number and its checksum here. The checksums are the ones that
# https://www.lua.org/ftp/ and Luau's releases on GitHub show.
set -euo pipefail
to=$1
work=$(mktemp -d)
mkdir -p "$to"

get() { # <address> <SHA-256> <file>
  curl -fsSL --retry 4 --retry-all-errors -o "$3" "$1"
  echo "$2  $3" | sha256sum --check --quiet
}

build() { # <version> <SHA-256> <name> <flags>...
  get "https://www.lua.org/ftp/lua-$1.tar.gz" "$2" "$work/$3.tar.gz"
  tar -xzf "$work/$3.tar.gz" -C "$work"
  local sources
  sources=$(ls "$work/lua-$1"/src/*.c | grep -v '/luac\.c$')
  # shellcheck disable=SC2086
  gcc -O2 "${@:4}" -o "$to/$3" $sources -lm
}

build 5.1.5 2640fc56a795f29d28ef15e13c34a47e223960b0240e8cb0a82d9b0738695333 lua51
# Like Espressif's for the pocket boards: the same version, and numbers of 32 bits.
build 5.5.1 1c4b4068d67061f2a2231ad2b5422e77acea1487ea9890f6320af614f4373dce lua55 -DLUA_32BITS=1

get https://github.com/luau-lang/luau/releases/download/0.751/luau-ubuntu.zip \
  5078ded062b0fbc9a9250974b4bcaa6cd10886c24ca4cefa75ef6ab6bd4af1e9 "$work/luau.zip"
unzip -q "$work/luau.zip" luau -d "$to"

rm -rf "$work"
ls -l "$to"
