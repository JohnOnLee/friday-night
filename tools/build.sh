#!/usr/bin/env bash
# Builds the game for Mac, Windows and Linux into build/. Needs Godot 4.7.2 (GODOT if it is not called
# `godot`) and its export templates.
set -euo pipefail
cd "$(dirname "$0")/.."
godot="${GODOT:-godot}"
version="$(sed -n 's/^config\/version="\(.*\)"$/\1/p' project.godot)"
name="FridayNight-$version"
mkdir -p build
touch build/.gdignore
"$godot" --headless --path . --import > build/import.log 2>&1

export_one() {  # preset, file
	mkdir -p "$(dirname "build/$2")"
	"$godot" --headless --path . --export-release "$1" "build/$2" > "build/$1.log" 2>&1 || true
	if [ ! -s "build/$2" ] || grep -qE "^(ERROR|SCRIPT ERROR)" "build/$1.log"; then
		cat "build/$1.log"
		echo "FAIL  $1"
		exit 1
	fi
	echo "built $1"
}
export_one macOS "$name-mac.zip"
export_one Windows "$name-windows/FridayNight.exe"
export_one Linux "$name-linux/FridayNight.x86_64"
"$godot" --headless --path . --script tools/notices.gd -- "$PWD/build/THIRD_PARTY.txt" | grep NOTICES
cd build
cp ../LICENSE LICENSE.txt
cp LICENSE.txt THIRD_PARTY.txt "$name-windows"
cp LICENSE.txt THIRD_PARTY.txt "$name-linux"
zip -q "$name-mac.zip" LICENSE.txt THIRD_PARTY.txt
rm -f "$name-windows.zip" "$name-linux.tar.gz"
zip -qr "$name-windows.zip" "$name-windows"
tar -czf "$name-linux.tar.gz" "$name-linux"
ls -l "$name-mac.zip" "$name-windows.zip" "$name-linux.tar.gz"
