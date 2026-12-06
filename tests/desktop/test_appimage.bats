#!/usr/bin/env bats
# AppImage con doble clic: ranitax-appimage pregunta, da permiso de ejecución, abre y (si se pide) lo agrega al menú.
# Ejecutar dentro de WSL como builder, desde la raíz del repo:  bats tests/desktop/test_appimage.bats

setup() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    D=pkgs/ranitax-desktop/root
    SCRIPT=$PWD/$D/usr/bin/ranitax-appimage
    export HOME="$BATS_TEST_TMPDIR/home" XDG_DATA_HOME="$BATS_TEST_TMPDIR/home/.local/share"
    mkdir -p "$HOME/Descargas" "$BATS_TEST_TMPDIR/bin"
    # rofi falso: elige la opción de $ELEGIR; notify-send y update-desktop-database no hacen nada
    printf '#!/bin/sh\ncat >/dev/null\nprintf "%%s\\n" "$ELEGIR"\n' > "$BATS_TEST_TMPDIR/bin/rofi"
    printf '#!/bin/sh\nexit 0\n' > "$BATS_TEST_TMPDIR/bin/notify-send"
    cp "$BATS_TEST_TMPDIR/bin/notify-send" "$BATS_TEST_TMPDIR/bin/update-desktop-database"
    chmod +x "$BATS_TEST_TMPDIR/bin/"*
    export PATH="$BATS_TEST_TMPDIR/bin:$PATH"
    # AppImage falso: con --appimage-extract deja un .DirIcon; si no, marca que se abrió
    APP="$HOME/Descargas/Juego-1.2-x86_64.AppImage"
    cat > "$APP" <<EOF
#!/bin/sh
if [ "\$1" = --appimage-extract ]; then mkdir -p squashfs-root && echo png > squashfs-root/.DirIcon; exit 0; fi
touch "$BATS_TEST_TMPDIR/abierto"
EOF
    chmod 644 "$APP"
}

esperar_abierto() {
    for _ in 1 2 3 4 5 6 7 8 9 10; do [ -e "$BATS_TEST_TMPDIR/abierto" ] && return 0; sleep 0.2; done
    return 1
}

@test "appimage: los .AppImage se abren con ranitax-appimage (mimeapps y .desktop)" {
    grep -qx 'application/vnd.appimage=ranitax-appimage.desktop' $D/etc/skel/.config/mimeapps.list
    grep -q '^MimeType=application/vnd.appimage;application/x-iso9660-appimage;' $D/usr/share/applications/ranitax-appimage.desktop
    grep -q "'fuse2'" pkgs/ranitax-desktop/PKGBUILD
}

@test "appimage: «Abrir» le da permiso de ejecución y lo abre sin moverlo" {
    ELEGIR="Abrir" run bash "$SCRIPT" "$APP"
    [ "$status" -eq 0 ]
    [ -x "$APP" ]
    esperar_abierto
    [ ! -d "$HOME/Aplicaciones" ]
}

@test "appimage: «Abrir y agregar al menú» lo mueve a ~/Aplicaciones con acceso e ícono" {
    ELEGIR="Abrir y agregar al menú de apps" run bash "$SCRIPT" "$APP"
    [ "$status" -eq 0 ]
    [ -x "$HOME/Aplicaciones/Juego-1.2-x86_64.AppImage" ]
    [ ! -e "$APP" ]
    d="$XDG_DATA_HOME/applications/appimage-Juego-1.2.desktop"
    grep -qx 'Name=Juego-1.2' "$d"
    grep -qx "Exec=\"$HOME/Aplicaciones/Juego-1.2-x86_64.AppImage\" %U" "$d"
    grep -qx "Icon=$XDG_DATA_HOME/icons/appimage/Juego-1.2.png" "$d"
    esperar_abierto
}

@test "appimage: «Cancelar» o cerrar el menú no toca nada" {
    ELEGIR="Cancelar" run bash "$SCRIPT" "$APP"
    [ "$status" -eq 0 ]
    [ ! -x "$APP" ]
    [ ! -e "$BATS_TEST_TMPDIR/abierto" ]
}
