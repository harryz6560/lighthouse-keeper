#!/bin/bash
# Exports the game and signs it with the local test key.
# .tools/android/tools holds empty placeholders that Godot looks for; signing uses Google's Apache-licensed apksig library.
set -e
cd "$(dirname "$0")"; P=$(pwd -W); J="/c/Program Files/Java/jdk-25.0.5.1/bin"; T=.tools/android
.tools/godot/bin/Godot_v4.8-stable_win64_console.exe --headless --path game --export-release Android "$P/$T/unsigned.apk" > $T/export.log 2>&1 || { cat $T/export.log; exit 1; }
"$J/java" -cp $T/apksig.jar $T/Sign.java $T/test.p12 $T/unsigned.apk build/android/LighthouseKeeper.apk 2>/dev/null
