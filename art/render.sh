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

# Logo, Ribbit Store y rana de fastfetch (con transparencia).
cp "$MARK" "$OUT/ranitax-logo.svg"
rsvg-convert -w 512 -h 512 "$MARK" | magick - "${SIN_FECHA[@]}" "$OUT/ranitax-logo.png"
rsvg-convert -w 256 -h 256 "$MARK" | magick - "${SIN_FECHA[@]}" "$OUT/fastfetch-frog.png"
cp art/src/ribbit-store.svg "$OUT/ribbit-store.svg"
rsvg-convert -w 512 -h 512 art/src/ribbit-store.svg | magick - "${SIN_FECHA[@]}" "$OUT/ribbit-store.png"

# Plymouth (256x256 con transparencia; el fondo #1a1b26 lo pinta el tema).
mkdir -p "$OUT/plymouth"
rsvg-convert -w 256 -h 256 "$MARK" | magick - "${SIN_FECHA[@]}" "$OUT/plymouth/rana.png"
rsvg-convert -w 256 -h 256 art/src/plymouth/rana-guino.svg | magick - "${SIN_FECHA[@]}" "$OUT/plymouth/rana-guino.png"
rsvg-convert -w 256 -h 256 art/src/plymouth/anillo.svg | magick - "${SIN_FECHA[@]}" "$OUT/plymouth/anillo.png"

# Syslinux BIOS (640x480 sin transparencia, paleta oficial; mitad inferior libre para el menú).
rsvg-convert -w 640 -h 480 art/src/syslinux-splash.svg | magick - -background '#1a1b26' -alpha remove -alpha off "${SIN_FECHA[@]}" "$OUT/syslinux-splash.png"

echo "Arte listo en $OUT:"
find "$OUT" -name '*.png' -printf '  %P\n' | sort
