#!/usr/bin/env bats
# ranitax-librewolf: si quedó un LibreWolf sin ventanas, se cierra antes de abrir (si no, se queda con la orden).

setup() {
    LW="$BATS_TEST_DIRNAME/../../pkgs/ranitax-interfaz/bin/ranitax-librewolf"
    B="$BATS_TEST_TMPDIR/bin"; mkdir -p "$B"
    export PATH="$B:$PATH" LOG="$BATS_TEST_TMPDIR/log" VIVO="$BATS_TEST_TMPDIR/vivo"
    : > "$LOG"
    printf '#!/bin/sh\n[ -e "$VIVO" ]\n' > "$B/pgrep"
    printf '#!/bin/sh\necho "pkill $*" >> "$LOG"\nrm -f "$VIVO"\n' > "$B/pkill"
    printf '#!/bin/sh\necho "librewolf $*" >> "$LOG"\n' > "$B/librewolf"
    printf '#!/bin/sh\n' > "$B/sleep"
    printf '#!/bin/sh\nprintf "%%s" "$CLIENTES"\n' > "$B/hyprctl"
    chmod +x "$B"/*
}

@test "sin LibreWolf abierto lo abre con los argumentos" {
    CLIENTES='[]' run bash "$LW" https://ranitaxos.invalid
    [ "$status" -eq 0 ]
    grep -qx 'librewolf https://ranitaxos.invalid' "$LOG"
    ! grep -q pkill "$LOG" || false
}

@test "con un LibreWolf con ventana no lo toca" {
    touch "$VIVO"
    CLIENTES='[{"class": "librewolf"}]' run bash "$LW"
    ! grep -q pkill "$LOG" || false
    grep -qx 'librewolf ' "$LOG"
}

@test "con un LibreWolf sin ventanas que no termina lo cierra y abre otro" {
    touch "$VIVO"
    CLIENTES='[{"class": "kitty"}]' run bash "$LW"
    grep -q '^pkill .*-x librewolf' "$LOG"
    grep -qx 'librewolf ' "$LOG"
}

@test "si hyprctl no responde no cierra nada" {
    touch "$VIVO"
    CLIENTES='' run bash "$LW"
    ! grep -q pkill "$LOG" || false
}
