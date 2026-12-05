#!/usr/bin/env bats
# Task 6: arte y ranitax-branding.
# Ejecutar dentro de WSL como builder, desde la raíz del repo:  bats tests/art/
# Los tests del paquete necesitan antes scripts/build-repo.sh.

ART=out/art
PALCHECK=tests/config/palette-check.py

setup_file() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    # render.sh no debe depender del directorio actual: se lanza desde otro sitio.
    repo=$PWD
    (cd /tmp && bash "$repo/art/render.sh") >&3 2>&1
}

setup() { cd "$BATS_TEST_DIRNAME/../.." || exit 1; }

tam() { identify -format '%wx%h' "$1"; }

# Los fondos son ilustraciones (degradados, luz, niebla): de ellos solo se exige que estén
# y que midan 2560x1440. La paleta estricta queda para el logo y la rana de fastfetch.
@test "los 4 fondos principales existen y todos los fondos miden 2560x1440" {
    for n in charca glass minimal noche; do
        [ -f "$ART/backgrounds/$n.png" ] || { echo "falta $n.png"; return 1; }
    done
    [ "$(ls "$ART"/backgrounds/*.png | wc -l)" -eq 4 ]
    for f in $ART/backgrounds/*.png; do
        [ "$(tam "$f")" = 2560x1440 ] || { echo "$f mide $(tam "$f")"; return 1; }
    done
}

@test "fastfetch 256x256, SDDM 1920x1080 y logo 512x512" {
    [ "$(tam $ART/fastfetch-frog.png)" = 256x256 ]
    [ "$(tam $ART/sddm-bg.png)" = 1920x1080 ]
    [ "$(tam $ART/ranitax-logo.png)" = 512x512 ]
    [ -s $ART/ranitax-logo.svg ]
    [ "$(tam $ART/ribbit-store.png)" = 512x512 ]
    [ -s $ART/ribbit-store.svg ]
}

@test "cada fondo tiene su miniatura 480x270 en thumbs/ (y no sobra ninguna)" {
    for f in $ART/backgrounds/*.png; do
        t=$ART/backgrounds/thumbs/$(basename "${f%.png}").jpg
        [ -f "$t" ] || { echo "falta $t"; return 1; }
        [ "$(tam "$t")" = 480x270 ] || { echo "$t mide $(tam "$t")"; return 1; }
    done
    [ "$(ls $ART/backgrounds/thumbs/*.jpg | wc -l)" -eq "$(ls $ART/backgrounds/*.png | wc -l)" ]
}

@test "Plymouth: rana, guiño y anillo a 256x256 con transparencia" {
    for n in rana rana-guino anillo; do
        f=$ART/plymouth/$n.png
        [ -f "$f" ] || { echo "falta $n.png"; return 1; }
        [ "$(tam "$f")" = 256x256 ] || { echo "$n mide $(tam "$f")"; return 1; }
        [ "$(identify -format '%[opaque]' "$f")" = False ] || { echo "$n no tiene transparencia"; return 1; }
    done
}

@test "logo, tienda, fastfetch y Plymouth usan solo colores de la paleta" {
    # tienen transparencia: se revisan sobre el fondo de la paleta
    for n in ranitax-logo fastfetch-frog ribbit-store; do
        magick "$ART/$n.png" -background '#1a1b26' -flatten "$BATS_TEST_TMPDIR/$n.png"
    done
    for n in rana rana-guino anillo; do
        magick "$ART/plymouth/$n.png" -background '#1a1b26' -flatten "$BATS_TEST_TMPDIR/ply-$n.png"
    done
    run python3 $PALCHECK "$BATS_TEST_TMPDIR/ranitax-logo.png" "$BATS_TEST_TMPDIR/fastfetch-frog.png" "$BATS_TEST_TMPDIR/ribbit-store.png" \
        "$BATS_TEST_TMPDIR/ply-rana.png" "$BATS_TEST_TMPDIR/ply-rana-guino.png" "$BATS_TEST_TMPDIR/ply-anillo.png"
    echo "$output"
    [ "$status" -eq 0 ]
}

@test "menú BIOS (syslinux): 640x480, sin transparencia y solo colores de la paleta" {
    f=$ART/syslinux-splash.png
    [ -f "$f" ]
    [ "$(tam "$f")" = 640x480 ]
    [ "$(identify -format '%[opaque]' "$f")" = True ]
    run python3 $PALCHECK "$f"
    echo "$output"
    [ "$status" -eq 0 ]
}

@test "instalador: la hoja de estilos de Calamares usa solo colores de la paleta" {
    run python3 $PALCHECK --css pkgs/ranitax-installer/root/etc/calamares/branding/ranitax/stylesheet.qss
    echo "$output"
    [ "$status" -eq 0 ]
}

@test "palette-check rechaza una imagen fuera de la paleta" {
    magick -size 64x64 xc:'#ff00ff' "$BATS_TEST_TMPDIR/mal.png"
    run python3 $PALCHECK "$BATS_TEST_TMPDIR/mal.png"
    [ "$status" -ne 0 ]
}

@test "palette-check --css: acepta la paleta (también rgba) y rechaza otros colores" {
    printf 'a { color: #84b98e; background: rgba(26, 27, 38, 0.8); }\n' > "$BATS_TEST_TMPDIR/ok.css"
    printf 'a { color: #123456; }\n' > "$BATS_TEST_TMPDIR/mal.css"
    run python3 $PALCHECK --css "$BATS_TEST_TMPDIR/ok.css"
    [ "$status" -eq 0 ]
    run python3 $PALCHECK --css "$BATS_TEST_TMPDIR/mal.css"
    [ "$status" -ne 0 ]
    [[ $output == *"#123456"* ]]
}

@test "render.sh no usa rutas absolutas del usuario" {
    run grep -nE '/mnt/c|/home/|Users|USERPROFILE|\$HOME' art/render.sh
    [ "$status" -ne 0 ]
}

@test "os-release: RanitaxOS, ID=ranitaxos, ID_LIKE=arch, LOGO y HOME_URL vacío" {
    f=pkgs/ranitax-branding/root/usr/share/ranitax/os-release
    ( set -e; source "$f"
      [ "$NAME" = RanitaxOS ] && [ "$PRETTY_NAME" = RanitaxOS ] && [ "$ID" = ranitaxos ] &&
      [ "$ID_LIKE" = arch ] && [ "$LOGO" = ranitax-logo ] && [ -z "${HOME_URL-}" ] )
}

@test "el hook se dispara con filesystem y con ranitax-branding" {
    f=pkgs/ranitax-branding/root/usr/share/libalpm/hooks/ranitax-os-release.hook
    grep -qx 'Target = filesystem' "$f"
    grep -qx 'Target = ranitax-branding' "$f"
    grep -qx 'When = PostTransaction' "$f"
}

@test "el paquete construido trae fondos, logo, os-release y hook (y no pisa archivos de filesystem)" {
    pkg=$(ls /srv/ranitax-repo/ranitax-branding-*.pkg.tar.zst | sort -V | tail -1)
    [ -n "$pkg" ]
    run bsdtar -tf "$pkg"
    for p in usr/share/backgrounds/ranitax/charca.png usr/share/backgrounds/ranitax/glass.png \
             usr/share/backgrounds/ranitax/minimal.png usr/share/backgrounds/ranitax/noche.png \
             usr/share/backgrounds/ranitax/thumbs/charca.jpg usr/share/backgrounds/ranitax/thumbs/glass.jpg \
             usr/share/backgrounds/ranitax/thumbs/minimal.jpg usr/share/backgrounds/ranitax/thumbs/noche.jpg \
             usr/share/pixmaps/ranitax-logo.svg usr/share/pixmaps/ranitax-logo.png \
             usr/share/ranitax/fastfetch-frog.png usr/share/ranitax/sddm-bg.png \
             usr/share/icons/hicolor/scalable/apps/ranitax-store.svg usr/share/icons/hicolor/512x512/apps/ranitax-store.png \
             usr/share/ranitax/os-release \
             usr/share/plymouth/themes/ranitax/ranitax.plymouth usr/share/plymouth/themes/ranitax/ranitax.script \
             usr/share/plymouth/themes/ranitax/rana.png usr/share/plymouth/themes/ranitax/rana-guino.png usr/share/plymouth/themes/ranitax/anillo.png \
             usr/share/libalpm/hooks/ranitax-os-release.hook usr/share/libalpm/scripts/ranitax-os-release; do
        grep -qx "$p" <<<"$output" || { echo "falta $p"; return 1; }
    done
    ! grep -qxE 'usr/lib/os-release|etc/issue|etc/os-release' <<<"$output" || false
}

@test "en un chroot: tras instalar y tras reinstalar filesystem, /etc/os-release es RanitaxOS" {
    tmp=$(mktemp -d)
    sudo mkarchroot -C scripts/chroot-pacman.conf "$tmp/root" base >/dev/null
    sudo install -m644 /etc/pacman.d/cachyos-mirrorlist "$tmp/root/etc/pacman.d/cachyos-mirrorlist"
    ns() { sudo arch-nspawn -C scripts/chroot-pacman.conf "$tmp/root" --bind-ro="$PWD/out/repo:/srv/ranitax-repo" "$@"; }
    # Caché propia: la del sistema (compartida por arch-nspawn) puede tener un paquete viejo con el mismo nombre.
    sudo mkdir -p "$tmp/root/var/cache/ranitax-test"
    ns pacman -Sy --noconfirm --cachedir /var/cache/ranitax-test ranitax-keyring ranitax-branding >/dev/null
    uno=$(sudo cat "$tmp/root/etc/os-release"); issue=$(sudo cat "$tmp/root/etc/issue")
    ns pacman -S --noconfirm --cachedir /var/cache/ranitax-test filesystem >/dev/null
    dos=$(sudo cat "$tmp/root/etc/os-release"); issue2=$(sudo cat "$tmp/root/etc/issue")
    sudo rm -rf "$tmp"
    [[ $uno == *"ID=ranitaxos"* ]]
    [[ $dos == *"ID=ranitaxos"* ]]
    # /etc/issue de Arch toma el nombre de os-release (agetty expande \S{PRETTY_NAME}).
    [[ $issue == *'\S{PRETTY_NAME}'* && $issue2 == *'\S{PRETTY_NAME}'* ]]
}

@test "palette-check --terminal: #bb9af7 y #7dcfff solo valen en la terminal" {
    printf 'color5 #bb9af7
color6 #7dcfff
' > "$BATS_TEST_TMPDIR/kitty.conf"
    run python3 $PALCHECK --css "$BATS_TEST_TMPDIR/kitty.conf"
    [ "$status" -ne 0 ]
    run python3 $PALCHECK --css --terminal "$BATS_TEST_TMPDIR/kitty.conf"
    [ "$status" -eq 0 ]
}

@test "tema de GRUB: colores de la paleta e imágenes de la selección presentes" {
    d=pkgs/ranitax-branding/root/usr/share/grub/themes/ranitax
    run python3 tests/config/palette-check.py --css "$d/theme.txt"
    echo "$output"
    [ "$status" -eq 0 ]
    for p in c n s e w ne nw se sw; do [ -f "$d/select_$p.png" ] || { echo "falta select_$p.png"; return 1; }; done
    grep -q 'id = "__timeout__"' "$d/theme.txt"
}

