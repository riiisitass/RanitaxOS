#!/usr/bin/env bats
# ranitax-tema: porte de quantum-theme a Hyprland. Se prueba en un HOME temporal (sin recargar nada).

setup() {
    T="$BATS_TEST_DIRNAME/../../pkgs/ranitax-interfaz/tema"
    export HOME="$BATS_TEST_TMPDIR/home" RANITAX_DEV=1 RANITAX_SHARE="$T" RANITAX_SYSTEM_SETTINGS="$T/settings.json"
    export XDG_CONFIG_HOME="$HOME/.config" XDG_STATE_HOME="$HOME/.local/state" XDG_DATA_HOME="$HOME/.local/share"
    export XDG_DATA_DIRS="$BATS_TEST_TMPDIR/share"
    mkdir -p "$HOME" "$BATS_TEST_TMPDIR/bin" "$BATS_TEST_TMPDIR/share/icons/WhiteSur-green-dark" "$BATS_TEST_TMPDIR/share/icons/WhiteSur-dark"
    touch "$BATS_TEST_TMPDIR/share/icons/WhiteSur-green-dark/index.theme" "$BATS_TEST_TMPDIR/share/icons/WhiteSur-dark/index.theme"
    # Sin máquina virtual (en WSL systemd-detect-virt diría que sí y apagaría el desenfoque) ni matugen
    printf '#!/bin/sh\nexit 1\n' > "$BATS_TEST_TMPDIR/bin/systemd-detect-virt"
    chmod +x "$BATS_TEST_TMPDIR/bin/systemd-detect-virt"
    export PATH="$BATS_TEST_TMPDIR/bin:$PATH"
    TEMA="python3 $T/ranitax-tema"
    S="$XDG_STATE_HOME/ranitax"
}

@test "de fábrica (estilo Ranitax): paleta fija de la rana, íconos WhiteSur verdes y esquinas redondas" {
    run $TEMA apply
    [ "$status" -eq 0 ]
    grep -q '"primary": "#9ece6a"' "$S/colors.json"
    grep -q '"surface": "#1a1b26"' "$S/colors.json"
    [ "$(cat "$S/icon-theme")" = "WhiteSur-green-dark" ]
    grep -q 'rounding = 14,' "$S/hyprland-tema.lua"
    grep -q 'active_border = { colors = { "rgba(9ece6aff)", "rgba(e0af68ff)" }' "$S/hyprland-tema.lua"
    grep -q 'blur = { enabled = true' "$S/hyprland-tema.lua"
    grep -q 'tema-vidrio' "$S/hyprland-tema.lua"
    ! grep -q 'tema-flotantes' "$S/hyprland-tema.lua"
    grep -q 'Generado por ranitax-tema' "$XDG_CONFIG_HOME/kitty/ranitax-tema.conf"
    grep -q '@define-color accent_color #9ece6a;' "$XDG_CONFIG_HOME/gtk-4.0/gtk.css"
    grep -q 'icon_theme=WhiteSur-green-dark' "$XDG_CONFIG_HOME/qt6ct/qt6ct.conf"
}

@test "otro estilo (Clásico, azul): la paleta se calcula y no quedan la rana ni sus íconos verdes" {
    run $TEMA set ui.style clasico
    run $TEMA set appearance.accent '#2F7BFF'
    run $TEMA set windows.corners sharp
    [ "$status" -eq 0 ]
    ! grep -q '"primary": "#9ece6a"' "$S/colors.json"
    [ "$(cat "$S/icon-theme")" = "WhiteSur-dark" ]
    grep -q 'rounding = 0,' "$S/hyprland-tema.lua"
}

@test "modo juego: sin animaciones ni desenfoque; al salir vuelven" {
    run $TEMA gamemode on
    [ "$status" -eq 0 ]
    grep -q 'animations = { enabled = false }' "$S/hyprland-tema.lua"
    grep -q 'blur = { enabled = false' "$S/hyprland-tema.lua"
    ! grep -q 'hl.animation' "$S/hyprland-tema.lua"
    run $TEMA gamemode off
    grep -q 'animations = { enabled = true }' "$S/hyprland-tema.lua"
}

@test "ventanas flotantes (como Quantum) y mouse: se escriben en el Lua de Hyprland" {
    run $TEMA set windows.tiling false
    run $TEMA set mouse.natural true
    [ "$status" -eq 0 ]
    grep -q 'tema-flotantes' "$S/hyprland-tema.lua"
    grep -q '        natural_scroll = true,' "$S/hyprland-tema.lua"
}

@test "no pisa un archivo editado a mano" {
    mkdir -p "$XDG_CONFIG_HOME/gtk-3.0"
    echo "mi css" > "$XDG_CONFIG_HOME/gtk-3.0/gtk.css"
    run $TEMA apply
    [ "$(cat "$XDG_CONFIG_HOME/gtk-3.0/gtk.css")" = "mi css" ]
}
