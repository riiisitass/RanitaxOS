#!/usr/bin/env bats
# Interfaz Charca (Quickshell): archivos, atajos, IPC, paleta y el respaldo a la interfaz clásica.
# Ejecutar dentro de WSL como builder, desde la raíz del repo:  bats tests/desktop/

setup() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    R=pkgs/ranitax-desktop/root
    Q=$R/etc/xdg/quickshell/ranitax
    H=$R/etc/skel/.config/hypr/hyprland.lua
    BIN=$BATS_TEST_TMPDIR/bin
    mkdir -p "$BIN"
    export PATH=$BIN:$PATH
}

stub() { printf '#!/bin/sh\n%s\n' "$2" > "$BIN/$1"; chmod +x "$BIN/$1"; }

@test "la interfaz trae todas sus piezas y shell.qml las usa" {
    for f in shell Tema Estado Sistema Notifs Barra Espacios Dock Fondo Lanzador Centro Emergentes Energia \
             Atajos Fondos Portapapeles Bienvenida Controles Capa Tarjeta Isla Icono Texto BotonIcono Interruptor Deslizador Aviso; do
        [ -f "$Q/$f.qml" ] || { echo "falta $f.qml"; return 1; }
    done
    for c in Fondo Barra Dock Emergentes Lanzador Centro Energia Atajos Fondos Portapapeles Bienvenida Controles; do
        grep -q "^ *$c {" "$Q/shell.qml" || { echo "shell.qml no usa $c"; return 1; }
    done
    grep -q 'pragma Singleton' "$Q/Tema.qml"
}

@test "cada atajo global de Hyprland tiene su GlobalShortcut en la interfaz" {
    nombres=$(grep -oE 'hl\.dsp\.global\("ranitax:[a-z]+"\)' "$H" | sed -E 's/.*ranitax:([a-z]+).*/\1/' | sort -u)
    [ -n "$nombres" ]
    for n in $nombres; do
        grep -q "name: \"$n\"" "$Q/Controles.qml" || { echo "sin GlobalShortcut: $n"; return 1; }
    done
}

@test "cada panel que piden los scripts por IPC existe en la interfaz" {
    for t in $(grep -ohE 'qs -c ranitax ipc call [a-z]+' $R/usr/bin/ranitax-* | awk '{print $NF}' | sort -u); do
        grep -q "target: \"$t\"" "$Q/Controles.qml" || { echo "sin IpcHandler: $t"; return 1; }
    done
}

@test "Hyprland arranca ranitax-shell y ya no Waybar ni swaync directamente" {
    grep -Fq 'hl.exec_cmd("ranitax-shell")' "$H"
    ! grep -Eq 'hl\.exec_cmd\("(waybar|swaync)"\)' "$H" || false
    grep -q "'quickshell'" pkgs/ranitax-desktop/PKGBUILD
    grep -q 'namespace = "^ranitax-(lanzador|centro|energia|atajos|fondos|portapapeles|bienvenida)$"' "$H"
}

@test "ranitax-shell: si Quickshell termina bien, sale sin abrir la interfaz clásica" {
    stub qs 'exit 0'
    stub waybar 'touch "$BATS_TEST_TMPDIR/waybar"'
    RANITAX_ESPERA=0 run bash $R/usr/bin/ranitax-shell
    [ "$status" -eq 0 ]
    [ ! -e "$BATS_TEST_TMPDIR/waybar" ]
}

@test "ranitax-shell: tras 3 caídas reintenta por software y tras otras 3 abre la interfaz clásica" {
    stub qs 'echo "${QT_QUICK_BACKEND:-gpu}" >> "$BATS_TEST_TMPDIR/intentos"; exit 1'
    stub waybar 'echo waybar >> "$BATS_TEST_TMPDIR/clasica"'
    stub swaync 'echo swaync >> "$BATS_TEST_TMPDIR/clasica"'
    stub ranitax-wallpaper-start 'echo fondo >> "$BATS_TEST_TMPDIR/clasica"'
    stub notify-send 'exit 0'
    RANITAX_ESPERA=0 run timeout 10 bash $R/usr/bin/ranitax-shell
    [ "$status" -eq 0 ]
    [ "$(grep -cx gpu "$BATS_TEST_TMPDIR/intentos")" -eq 3 ]
    [ "$(grep -cx software "$BATS_TEST_TMPDIR/intentos")" -eq 3 ]
    [ "$(wc -l < "$BATS_TEST_TMPDIR/intentos")" -eq 6 ]
    sleep 0.3
    grep -qx waybar "$BATS_TEST_TMPDIR/clasica"
    grep -qx swaync "$BATS_TEST_TMPDIR/clasica"
    grep -qx fondo "$BATS_TEST_TMPDIR/clasica"
}

@test "los menús de Rofi primero intentan el panel de la interfaz" {
    for s in ranitax-control:centro ranitax-power-menu:energia ranitax-keys:atajos ranitax-wallpaper:fondos ranitax-clipboard:portapapeles ranitax-welcome:bienvenida; do
        grep -q "qs -c ranitax ipc call ${s#*:} alternar" "$R/usr/bin/${s%%:*}" || { echo "${s%%:*} no usa la interfaz"; return 1; }
    done
}

@test "la interfaz no usa colores fuera de la paleta ni hex de 8 dígitos (Qt los lee como #AARRGGBB)" {
    run python3 tests/config/palette-check.py --css "$Q"/*.qml
    echo "$output"
    [ "$status" -eq 0 ]
    ! grep -Eq '"#[0-9a-fA-F]{8}"' "$Q"/*.qml || false
}

@test "el fondo lee la misma ruta que escribe el selector (hyprpaper.conf)" {
    grep -q '/.config/hypr/hyprpaper.conf' "$Q/Fondo.qml"
    grep -q 'hyprpaper.conf' "$Q/Fondos.qml"
    grep -q 'path = %s' "$Q/Fondos.qml"
}

@test "íconos: GTK, Qt, Rofi, Hyprland y la interfaz usan WhiteSur verde, que viene como dependencia" {
    R="$BATS_TEST_DIRNAME/../../pkgs/ranitax-desktop"
    t=WhiteSur-green-dark
    grep -qx "gtk-icon-theme-name=$t" "$R/root/etc/skel/.config/gtk-3.0/settings.ini"
    grep -qx "gtk-icon-theme-name=$t" "$R/root/etc/skel/.config/gtk-4.0/settings.ini"
    grep -qx "icon_theme=$t" "$R/root/etc/skel/.config/qt6ct/qt6ct.conf"
    grep -Fq "icon-theme: \"$t\";" "$R/root/etc/skel/.config/rofi/config.rasi"
    grep -Fq "icon-theme $t" "$R/root/etc/skel/.config/hypr/hyprland.lua"
    grep -qx "//@ pragma IconTheme $t" "$R/root/etc/xdg/quickshell/ranitax/shell.qml"
    grep -q "'whitesur-icon-theme'" "$R/PKGBUILD"
    grep -q -- "-t default green" "$BATS_TEST_DIRNAME/../../pkgs/aur/whitesur-icon-theme/PKGBUILD"
}
