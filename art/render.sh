#!/usr/bin/env bash
# RanitaxOS: prepara el arte (fondos, miniaturas, SDDM, logo y fastfetch) en out/art a partir de art/src.
# Uso (dentro de WSL, desde cualquier carpeta): bash art/render.sh
# Necesita rsvg-convert (librsvg) y magick (imagemagick). Salida reproducible (sin fechas en los PNG).
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")/.."

OUT=out/art
MARK=art/src/frog_mark.svg
SRC_BG=art/src/backgrounds
SIN_FECHA=(-strip -define 'png:exclude-chunks=date,time')

rm -rf "$OUT"
mkdir -p "$OUT/backgrounds/thumbs"

# Fondos estáticos principales (2560x1440) y sus miniaturas (480x270).
cp "$SRC_BG"/*.png "$OUT/backgrounds/"
for f in "$OUT"/backgrounds/*.png; do
    magick "$f" -resize 480x270^ -gravity center -extent 480x270 -strip -quality 85 \
        "$OUT/backgrounds/thumbs/$(basename "${f%.png}").jpg"
done

# SDDM (1920x1080): escena nocturna con el centro despejado para la tarjeta.
magick "$SRC_BG/noche.png" -filter Lanczos -resize 1920x1080^ -gravity center -extent 1920x1080 \
    -alpha off "${SIN_FECHA[@]}" "$OUT/sddm-bg.png"

# Logo y rana de fastfetch (con transparencia).
cp "$MARK" "$OUT/ranitax-logo.svg"
rsvg-convert -w 512 -h 512 "$MARK" | magick - "${SIN_FECHA[@]}" "$OUT/ranitax-logo.png"
rsvg-convert -w 256 -h 256 "$MARK" | magick - "${SIN_FECHA[@]}" "$OUT/fastfetch-frog.png"

echo "Arte listo en $OUT:"
find "$OUT" -name '*.png' -printf '  %P\n' | sort
