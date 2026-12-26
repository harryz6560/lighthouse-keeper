#!/bin/bash
# tools/apptest.sh "<w>x<h> --auto-..." ...   each argument is one app instance, run side by side
cd "$(dirname "$0")/../.."; P=$(pwd -W); G=$(ls "$PWD"/.tools/godot/bin/*console*.exe); T=$(mktemp -d); i=0
for s in "$@"; do i=$((i+1)); set -- $s; ( r=$1; shift; timeout 85 "$G" --path "$P/game" $EXTRA -- --auto-size=$r "$@" 2>&1 | grep -vE '^Godot|^$|still in use|cleanup|clear \(|leaked|^Vulkan' | cut -c1-200 | uniq -c | head -45 > $T/$i.txt; echo "exit ${PIPESTATUS[0]}" >> $T/$i.txt ) & done; wait
for f in $T/*.txt; do echo "== $f"; cat $f; done
