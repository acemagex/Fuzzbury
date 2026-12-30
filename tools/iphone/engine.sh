#!/bin/bash
# Compiles LÖVE 11.5 for the iPhone app, on GitHub's Mac (.github/workflows/iphone-app.yml). It takes minutes, so what
# comes out is kept, and this runs again only when a line in here changes.
#
#   bash tools/iphone/engine.sh <folder> [iphonesimulator|iphoneos]
#
# <folder> gets liblove.a with LÖVE and all its libraries, love.o with its start, and LÖVE's list of licences.
set -euo pipefail

LOVE=6eb8d546736d5915a8b5af30b2cf33456dfdcb1a      # github.com/love2d/love, the tag 11.5
LIBRARIES=5077db3cd05bc8323334e91d14e5847f7aa090a2 # github.com/love2d/love-apple-dependencies, the tag 11.5
OLDEST=15.0 # runs on every iPhone and iPad that iOS 13 runs on. Also in program.sh and Info.plist

mkdir -p "$1"
out=$(cd "$1" && pwd)
sdk=${2:-iphonesimulator}
work=$(mktemp -d)

# One commit, and only the folders that we need. Its number is a checksum of all that is in it.
fetch() { # address, commit, where to, folders...
  git init -q "$3"
  git -C "$3" remote add origin "$1"
  git -C "$3" sparse-checkout set "${@:4}"
  git -C "$3" fetch -q --depth 1 --filter=blob:none origin "$2"
  git -C "$3" -c advice.detachedHead=false checkout -q FETCH_HEAD
  [ "$(git -C "$3" rev-parse HEAD)" = "$2" ]
}
fetch https://github.com/love2d/love.git $LOVE "$work/love" src platform/xcode
fetch https://github.com/love2d/love-apple-dependencies.git $LIBRARIES "$work/apple" iOS/libraries
libraries=$work/love/platform/xcode/ios/libraries
rm -rf "$libraries"
mv "$work/apple/iOS/libraries" "$libraries"
cd "$work/love"

xcodebuild -version
if ! xcodebuild -project platform/xcode/liblove.xcodeproj -target liblove-ios -configuration Release -sdk "$sdk" \
  ARCHS=arm64 ONLY_ACTIVE_ARCH=NO IPHONEOS_DEPLOYMENT_TARGET=$OLDEST CODE_SIGNING_ALLOWED=NO \
  GCC_GENERATE_DEBUGGING_SYMBOLS=NO GCC_WARN_INHIBIT_ALL_WARNINGS=YES COMPILER_INDEX_STORE_ENABLE=NO \
  SYMROOT="$work/made" OBJROOT="$work/between" > "$work/log.txt" 2>&1; then
  grep -n 'error' "$work/log.txt" | head -40 || true
  tail -40 "$work/log.txt"
  exit 1
fi
cp "$work/made/Release-$sdk/liblove.a" "$out/"

if [ "$sdk" = iphoneos ]; then
  target=arm64-apple-ios$OLDEST kind='*/ios-arm64*/Headers' other='*simulator*'
else
  target=arm64-apple-ios$OLDEST-simulator kind='*simulator/Headers' other=none
fi
headers() { find "$libraries/$1.xcframework" -type d -path "$kind" -not -path "$other"; }
xcrun -sdk "$sdk" clang++ -target $target -std=c++11 -O2 -w -DLOVE_APPLE_USE_FRAMEWORKS \
  -Isrc -Isrc/modules -Isrc/libraries -I"$(headers SDL2)" -I"$(headers Lua)" -c src/love.cpp -o "$out/love.o"
cp license.txt "$out/"
ls -l "$out"
