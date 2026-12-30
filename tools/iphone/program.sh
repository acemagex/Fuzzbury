#!/bin/bash
# Links the iPhone app's program and packs its pictures, on GitHub's Mac. It takes seconds.
#
#   bash tools/iphone/program.sh <folder of engine.sh> <Pictures.xcassets of build.js> <where to> [iphonesimulator|iphoneos]
#
# <where to> gets the program, icons/ with its pictures, LÖVE's list of licences, and asks.txt: everything that the
# program asks the phone's system for. Apple has rules about some of that (knowledge/technical/iphone-app.md).
set -euo pipefail

OLDEST=15.0 # also in engine.sh and Info.plist

engine=$1 pictures=$2 out=$3 sdk=${4:-iphonesimulator}
target=arm64-apple-ios$OLDEST
[ "$sdk" = iphoneos ] || target=$target-simulator
mkdir -p "$out/icons"

# CoreBluetooth is for SDL's game controllers. The game never starts them, so the phone never asks the player about it.
frameworks=()
for name in AudioToolbox AVFoundation CoreBluetooth CoreGraphics CoreHaptics CoreMotion Foundation GameController Metal OpenAL OpenGLES QuartzCore UIKit; do
  frameworks+=(-framework "$name")
done
# -ObjC: some of SDL's classes are only asked for by name while it runs, and the linker would leave them out.
xcrun -sdk "$sdk" clang++ -target $target -O2 -fobjc-arc -ObjC -dead_strip "$(dirname "$0")/main.m" "$engine/love.o" "$engine/liblove.a" \
  "${frameworks[@]}" -lz -lbz2 -o "$out/Fuzzbury"
cp "$engine/license.txt" "$out/"
{ xcrun nm -u "$out/Fuzzbury" | sort; xcrun otool -L "$out/Fuzzbury"; } > "$out/asks.txt"

xcrun actool "$pictures" --compile "$out/icons" --platform "$sdk" --minimum-deployment-target $OLDEST --app-icon AppIcon \
  --target-device iphone --target-device ipad --output-partial-info-plist "$out/icons.plist" --errors --warnings
cat "$out/icons.plist"
ls -lR "$out"
