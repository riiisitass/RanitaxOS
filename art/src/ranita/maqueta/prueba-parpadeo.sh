#!/bin/bash
# prueba-parpadeo.sh: tira de fotogramas (a 50 fps) del primer parpadeo, recortada a los ojos.
set -e
cd "$(dirname "$0")"
t=$(mktemp -d)
python3 animacion.py "$t" 50 >/dev/null
for i in $(seq 104 115); do
  rsvg-convert "$t/f0$i.svg" -o "$t/p$i.png"
  magick "$t/p$i.png" -crop 360x150+460+190 +repage "$t/c$i.png"
done
magick montage "$t"/c*.png -tile 4x -geometry +3+3 -background '#16161e' parpadeo-prueba.png
rm -rf "$t"
