#!/usr/bin/env bash
# Records the film on the README into build/film/. Needs Godot, ffmpeg, img2webp (from webp) and a screen.
# tools/film.sh             all scenes, joined into film.mp4 (with sound) and docs/film.webp (without)
# tools/film.sh fight       just that scene, as build/film/fight.mp4
set -euo pipefail
cd "$(dirname "$0")/.."
godot="${GODOT:-godot}"
out=build/film
all=(drop fight scope grenade title)
mkdir -p "$out"
touch build/.gdignore

record() {
	local log="$out/$1.log" from to
	"$godot" --path . --resolution 1920x1080 --fixed-fps 60 --write-movie "$out/$1.avi" -- "--film=$1" --lang=en > "$log" 2>&1
	from="$(sed -n 's/^FILM action //p' "$log")"
	to="$(sed -n 's/^FILM cut //p' "$log")"
	if [ -z "$from" ] || [ -z "$to" ] || grep -q "SCRIPT ERROR" "$log"; then
		tail -20 "$log"
		echo "FAIL  $1"
		return 1
	fi
	ffmpeg -v error -y -ss "$(echo "$from/60" | bc -l)" -i "$out/$1.avi" -t "$(echo "($to-$from)/60" | bc -l)" \
		-c:v libx264 -crf 16 -preset fast -pix_fmt yuv420p -c:a aac -b:a 192k -ar 48000 "$out/$1.mp4"
	rm "$out/$1.avi"
	echo "filmed $1, $(echo "scale=1; ($to-$from)/60" | bc) s"
}

if [ $# -gt 0 ]; then
	record "$1"
	exit
fi
for i in 0 2 4; do  # two at a time
	record "${all[$i]}" & one=$!
	if [ $((i + 1)) -lt ${#all[@]} ]; then record "${all[$((i + 1))]}"; fi
	wait "$one"
done
inputs=()
graph=""
for i in "${!all[@]}"; do
	inputs+=(-i "$out/${all[$i]}.mp4")
	graph+="[$i:v][$i:a]"
done
ffmpeg -v error -y "${inputs[@]}" -filter_complex "${graph}concat=n=${#all[@]}:v=1:a=1[v][a];[a]loudnorm=I=-16:TP=-1.5[s]" \
	-map "[v]" -map "[s]" -c:v libx264 -crf 20 -preset slow -pix_fmt yuv420p -c:a aac -b:a 160k -ar 48000 -movflags +faststart "$out/film.mp4"
rm -rf "$out/frames"
mkdir "$out/frames"
ffmpeg -v error -i "$out/film.mp4" -vf "fps=20,scale=800:-2:flags=lanczos" "$out/frames/%04d.png"
img2webp -loop 0 -lossy -q 55 -m 4 -d 50 "$out"/frames/*.png -o docs/film.webp > /dev/null
ls -l "$out/film.mp4" docs/film.webp
