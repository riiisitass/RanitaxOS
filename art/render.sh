#!/usr/bin/env bash
# RanitaxOS: genera el arte (fondos, logo, fastfetch, SDDM) en out/art a partir de art/src.
# Uso (dentro de WSL, desde cualquier carpeta): bash art/render.sh
# Necesita rsvg-convert (librsvg), magick (imagemagick) y python3. Salida reproducible (sin fechas en los PNG).
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")/.."

OUT=out/art
MARK=art/src/frog_mark.svg
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

PALETA=(1a1b26 24283b 2f344d 565f89 a9b1d6 c0caf5 84b98e 9cc9a4 6fa67b b6dcbc 3f6a4b eef2ff 7aa2f7 e0af68 f7768e)
SIN_FECHA=(-strip -define 'png:exclude-chunks=date,time')

rm -rf "$OUT"
mkdir -p "$OUT/backgrounds"
python3 art/make_svgs.py "$MARK" "$tmp"

# Fondos 2560x1440.
for n in charca noche lirios minimal; do
    rsvg-convert -w 2560 -h 1440 "$tmp/$n.svg" | magick - -alpha off "${SIN_FECHA[@]}" "$OUT/backgrounds/$n.png"
done
# Pixel art: se dibuja a 160x90, se lleva a la paleta exacta sin tramado y se amplía x16 sin suavizar.
args=()
for c in "${PALETA[@]}"; do args+=("xc:#$c"); done
magick "${args[@]}" +append "$tmp/paleta.png"
rsvg-convert -w 160 -h 90 "$tmp/pixel.svg" -o "$tmp/pixel.png"
magick "$tmp/pixel.png" -alpha off -dither None -remap "$tmp/paleta.png" -filter point -resize 1600% \
    "${SIN_FECHA[@]}" "$OUT/backgrounds/pixel.png"

# Miniaturas 480x270 para el selector de fondos (Super+W busca thumbs/<nombre>.jpg antes que el PNG
# de 2560x1440). Cubre también los fondos ilustrados que se dejen a mano en out/art/backgrounds.
mkdir -p "$OUT/backgrounds/thumbs"
for f in "$OUT"/backgrounds/*.png; do
    magick "$f" -resize 480x270^ -gravity center -extent 480x270 -strip -quality 85         "$OUT/backgrounds/thumbs/$(basename "${f%.png}").jpg"
done

# SDDM (1920x1080): la escena "noche".
rsvg-convert -w 1920 -h 1080 "$tmp/noche.svg" | magick - -alpha off "${SIN_FECHA[@]}" "$OUT/sddm-bg.png"

# Logo y rana de fastfetch (con transparencia).
cp "$MARK" "$OUT/ranitax-logo.svg"
rsvg-convert -w 512 -h 512 "$MARK" | magick - "${SIN_FECHA[@]}" "$OUT/ranitax-logo.png"
rsvg-convert -w 256 -h 256 "$MARK" | magick - "${SIN_FECHA[@]}" "$OUT/fastfetch-frog.png"

echo "Arte listo en $OUT:"
find "$OUT" -name '*.png' -printf '  %P\n' | sort
