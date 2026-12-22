#!/usr/bin/env bash
# The checks that need no window. Set GODOT if Godot is not on the path as `godot`.
set -u
cd "$(dirname "$0")/.."
godot="${GODOT:-godot}"
out="$(mktemp -d)"
trap 'rm -rf "$out"' EXIT

"$godot" --headless --path . --import > "$out/import.log" 2>&1 || { cat "$out/import.log"; echo "FAIL  import"; exit 1; }

"$godot" --headless --path . --script tools/check_words.gd > "$out/words.log" 2>&1
grep -E "^WORDS|^  " "$out/words.log" | grep -v " at: "
grep -q "^WORDS.*-> ok" "$out/words.log" || { grep -E "ERROR" "$out/words.log"; echo "FAIL  words"; exit 1; }

# name, and the words its output must hold when it has run to the end
checks=("packcheck|PACK" "groundcheck|GROUND" "dropsim|DROP" "matchsim|MATCH end at")
pids=()
for c in "${checks[@]}"; do
	"$godot" --headless --path . -- "--${c%%|*}" > "$out/${c%%|*}.log" 2>&1 &
	pids+=($!)
done
bad=0
for i in "${!checks[@]}"; do
	name="${checks[$i]%%|*}"
	wait "${pids[$i]}"; code=$?
	if [ $code -ne 0 ] || grep -qE "SCRIPT ERROR|Parse Error|-> FAIL" "$out/$name.log" || ! grep -q "${checks[$i]#*|}" "$out/$name.log"; then
		echo "FAIL  $name (exit $code)"
		grep -E "SCRIPT ERROR|Parse Error" -A 3 "$out/$name.log" | head -40
		tail -15 "$out/$name.log"
		bad=1
	else
		echo "ok    $name: $(grep "${checks[$i]#*|}" "$out/$name.log" | tail -1)"
	fi
done
exit $bad
