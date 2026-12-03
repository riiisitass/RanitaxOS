#!/bin/bash
# hacer-gif.sh: genera la maqueta animada (GIF) y un fotograma suelto para revisar.
#   bash art/src/ranita/maqueta/hacer-gif.sh [fps]
set -e
aqui="$(cd "$(dirname "$0")" && pwd)"
fps="${1:-25}"
t=$(mktemp -d)
python3 "$aqui/animacion.py" "$t" "$fps" >/dev/null
for f in "$t"/f*.svg; do rsvg-convert "$f" -o "${f%.svg}.png" &
  [ "$(jobs -r | wc -l)" -ge 8 ] && wait -n
done
wait
d=$((100 / fps))
magick -delay "$d" -loop 0 "$t"/f*.png -resize 960x540 -layers Optimize "$aqui/instalacion.gif"
cp "$t/f0120.png" "$aqui/fotograma-mitad.png"
rm -rf "$t"
ls -la "$aqui/instalacion.gif"
