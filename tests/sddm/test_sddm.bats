#!/usr/bin/env bats
# Task 8: ranitax-sddm-theme.
# Ejecutar dentro de WSL como builder, desde la raíz del repo:  bats tests/sddm/
# El test del paquete construido necesita antes scripts/build-repo.sh.

setup() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    R=pkgs/ranitax-sddm-theme/root
    T=$R/usr/share/sddm/themes/ranitax
    CONF=$R/usr/lib/sddm/sddm.conf.d/zz-ranitax.conf
}

@test "qmllint Main.qml sin errores" {
    command -v /usr/lib/qt6/bin/qmllint >/dev/null || skip "qmllint no instalado"
    # SDDM inyecta en runtime las propiedades de contexto config, sddm, userModel
    # y sessionModel; el análisis estático no las conoce, así que la categoría
    # «unqualified» se desactiva (solo para esas). Tipos, propiedades inexistentes
    # y errores de sintaxis siguen activos.
    #
    # Se asevera sobre el CONTENIDO, no sobre el código de salida: qmllint < 6.5
    # (p. ej. el 6.4.2 de Debian) sale 255 por no hallar el builtin jsroot.qmltypes
    # —introducido en Qt 6.5—, aviso puramente ambiental ajeno al tema. Un problema
    # real del archivo siempre lleva «Main.qml:LÍNEA:COLUMNA:» o «Error:».
    run /usr/lib/qt6/bin/qmllint --unqualified disable "$T/Main.qml"
    echo "$output"
    ! grep -E 'Main\.qml:[0-9]+:[0-9]+:' <<<"$output" || false
    ! grep -E '^Error:' <<<"$output" || false
}

@test "Main.qml solo usa colores de la paleta" {
    run python3 tests/config/palette-check.py --css "$T/Main.qml"
    echo "$output"
    [ "$status" -eq 0 ]
}

@test "zz-ranitax.conf: tema ranitax, Wayland, nunca [Autologin] y se lee después del default.conf de sddm" {
    [[ $(basename "$CONF") > default.conf ]]
    grep -qx '\[Theme\]' "$CONF"
    grep -qx 'Current=ranitax' "$CONF"
    grep -qx 'DisplayServer=wayland' "$CONF"
    ! grep -q 'Autologin' "$CONF" || false
}

@test "el greeter en Wayland tiene compositor (weston) con teclado latam" {
    grep -q '^CompositorCommand=weston --shell=kiosk' "$CONF"
    grep -q 'weston' pkgs/ranitax-sddm-theme/PKGBUILD
    ini=$(grep -o -- '-c [^ ]*' "$CONF" | cut -d' ' -f2)
    grep -qx 'keymap_layout=latam' "$R$ini"
}

@test "sin logo en la tarjeta (la rana ya está en el fondo) y selector de sesión legible" {
    ! grep -q 'ranitax-logo' "$T/Main.qml" || false
    grep -q 'font.pixelSize: 15' "$T/Main.qml"
}

@test "metadata: tema Qt6 con Main.qml y theme.conf" {
    m=$T/metadata.desktop
    grep -qx 'MainScript=Main.qml' "$m"
    grep -qx 'ConfigFile=theme.conf' "$m"
    grep -qx 'QtVersion=6' "$m"
    grep -qx 'background=/usr/share/ranitax/sddm-bg.png' "$T/theme.conf"
}

@test "el greeter carga el tema sin errores de QML (modo prueba en Xvfb)" {
    command -v sddm-greeter-qt6 || skip "sddm no instalado"
    [[ -f out/art/sddm-bg.png ]] || skip "falta out/art (scripts/build-repo.sh)"
    th=$(mktemp -d); cp -r "$T/." "$th/"
    # Las imágenes de ranitax-branding no están instaladas en WSL: se usan las generadas en out/art.
    sed -i "s|/usr/share/ranitax/sddm-bg.png|$PWD/out/art/sddm-bg.png|" "$th/theme.conf"
    # QT_QPA_PLATFORM=xcb: si no, en WSLg Qt abre la ventana en la pantalla de Windows y no en Xvfb.
    run timeout 15 env QT_QPA_PLATFORM=xcb xvfb-run -a sddm-greeter-qt6 --test-mode --theme "$th"
    rm -rf "$th"
    echo "$output"
    # Cualquier aviso de QML sobre el tema (tipos, imágenes que no cargan, errores de JS).
    ! grep -E 'file://.*Main\.qml:[0-9]+' <<<"$output" || false
    ! grep -Ei 'error decoding|is not a type|is not installed|ReferenceError|TypeError' <<<"$output" || false
}

@test "el paquete construido trae el tema y la configuración" {
    pkg=$(ls /srv/ranitax-repo/ranitax-sddm-theme-*.pkg.tar.zst | sort -V | tail -1)
    [ -n "$pkg" ]
    run bsdtar -tf "$pkg"
    for p in usr/share/sddm/themes/ranitax/Main.qml usr/share/sddm/themes/ranitax/metadata.desktop \
             usr/lib/sddm/sddm.conf.d/zz-ranitax.conf; do
        grep -qx "$p" <<<"$output" || { echo "falta $p"; return 1; }
    done
}
