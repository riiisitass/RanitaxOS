#!/usr/bin/env bats
# Modo Juego: además de apagar lo visual, pide GameMode de Feral, activa VRR y el modo sin espera en pantalla completa.
# Ejecutar dentro de WSL como builder, desde la raíz del repo:  bats tests/interfaz/

setup() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    T=pkgs/ranitax-interfaz/tema
    J=pkgs/ranitax-interfaz/bin/ranitax-juegos
    Q=pkgs/ranitax-interfaz/files/ranitax
    export HOME="$BATS_TEST_TMPDIR/home" RANITAX_DEV=1 RANITAX_SHARE="$PWD/$T" RANITAX_SYSTEM_SETTINGS="$PWD/$T/settings.json"
    export XDG_CONFIG_HOME="$HOME/.config" XDG_STATE_HOME="$HOME/.local/state" XDG_DATA_HOME="$HOME/.local/share"
    mkdir -p "$HOME" "$BATS_TEST_TMPDIR/bin"
    printf '#!/bin/sh\nexit 1\n' > "$BATS_TEST_TMPDIR/bin/systemd-detect-virt"
    chmod +x "$BATS_TEST_TMPDIR/bin/systemd-detect-virt"
    export PATH="$BATS_TEST_TMPDIR/bin:$PATH"
    L="$XDG_STATE_HOME/ranitax/hyprland-tema.lua"
}

@test "tema: el Modo Juego apaga sombras y activa VRR, tearing y la regla sin espera" {
    run python3 "$T/ranitax-tema" gamemode on
    [ "$status" -eq 0 ]
    grep -q 'shadow = { enabled = false }' "$L"
    grep -q 'misc = { vrr = 2 },' "$L"
    grep -q '        allow_tearing = true,' "$L"
    grep -q 'tema-juego-sin-espera.*fullscreen = true.*immediate = true' "$L"
}

@test "tema: fuera del Modo Juego todo vuelve a como venía de fábrica" {
    python3 "$T/ranitax-tema" gamemode on
    run python3 "$T/ranitax-tema" gamemode off
    [ "$status" -eq 0 ]
    grep -q 'shadow = { enabled = true' "$L"
    grep -q 'misc = { vrr = 0 },' "$L"
    grep -q '        allow_tearing = false,' "$L"
    ! grep -q 'tema-juego-sin-espera' "$L"
}

@test "tema: un solo «general» en la tabla de Lua (una clave repetida borraría la anterior)" {
    python3 "$T/ranitax-tema" gamemode on
    [ "$(grep -c '^    general = {' "$L")" -eq 1 ]
    [ "$(grep -c '^    misc = ' "$L")" -eq 1 ]
}

@test "interfaz: mientras dure el Modo Juego se pide GameMode con gamemoded -r" {
    grep -q 'running: root.gameMode' "$Q/services/Shell.qml"
    grep -q 'command: \["gamemoded", "-r"\]' "$Q/services/Shell.qml"
}

# Juego nativo de prueba y programas falsos que anotan con qué se los llamó
juego_falso() {
    mkdir -p "$BATS_TEST_TMPDIR/apps"
    printf '[Desktop Entry]\nType=Application\nName=Juego\nExec=juego-falso %%U\n' > "$BATS_TEST_TMPDIR/apps/juego.desktop"
    for p in gamescope gamemoderun; do
        printf '#!/bin/sh\necho "%s $*" >> "%s/llamadas"\n' "$p" "$BATS_TEST_TMPDIR" > "$BATS_TEST_TMPDIR/bin/$p"
        chmod +x "$BATS_TEST_TMPDIR/bin/$p"
    done
}

esperar_llamada() {
    for _ in $(seq 50); do [ -s "$BATS_TEST_TMPDIR/llamadas" ] && return 0; sleep 0.1; done
    return 1
}

@test "juegos: con el Modo Juego, un juego nativo en gamescope se abre con gamemoderun" {
    juego_falso
    mkdir -p "$XDG_STATE_HOME/ranitax" && touch "$XDG_STATE_HOME/ranitax/gamemode"
    run python3 "$J" lanzar nativo "$BATS_TEST_TMPDIR/apps/juego.desktop" --gamescope
    [ "$status" -eq 0 ]
    esperar_llamada
    grep -qx 'gamemoderun gamescope -f -- juego-falso' "$BATS_TEST_TMPDIR/llamadas"
}

@test "juegos: sin el Modo Juego, gamescope se abre solo" {
    juego_falso
    run python3 "$J" lanzar nativo "$BATS_TEST_TMPDIR/apps/juego.desktop" --gamescope
    [ "$status" -eq 0 ]
    esperar_llamada
    grep -qx 'gamescope -f -- juego-falso' "$BATS_TEST_TMPDIR/llamadas"
}

@test "Modo Juego: libera memoria (fondo animado y widgets descargados, motor del asistente apagado, gc)" {
    Q=pkgs/ranitax-interfaz/files/ranitax
    grep -qF 'active: win.anim && !win.live && !win.secondary && !Shell.gameMode' "$Q/modules/Background.qml"
    grep -qF 'win.isPrimary && !Shell.gameMode ? win.widgets.map' "$Q/modules/desktop/DesktopIcons.qml"
    grep -qF 'function onGameModeChanged() { win.syncWidgets(); }' "$Q/modules/desktop/DesktopIcons.qml"
    grep -qF '!Shell.gameMode' "$Q/services/Assistant.qml"
    grep -qF 'onTriggered: if (root.gameMode) gc()' "$Q/services/Shell.qml"
}
