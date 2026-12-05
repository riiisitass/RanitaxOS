#!/usr/bin/env bats
# ribbit gpu / fan / battery (Task 5).
load helpers

setup() { setup_ribbit; fixture_sistema; }

@test "gpu integrated muestra el aviso de HDMI y cambia el modo" {
    run "$RIBBIT" gpu integrated
    [ "$status" -eq 0 ]
    [[ $output == *"HDMI"* ]]
    called "supergfxctl -m Integrated"
}

@test "gpu hybrid cambia el modo sin aviso de HDMI" {
    run "$RIBBIT" gpu hybrid
    [ "$status" -eq 0 ]
    [[ $output != *"HDMI"* ]]
    called "supergfxctl -m Hybrid"
}

@test "gpu sin argumentos muestra el modo actual; modo desconocido sale 2" {
    run "$RIBBIT" gpu
    [ "$status" -eq 0 ]
    [[ $output == *"Hybrid"* ]]
    run "$RIBBIT" gpu dedicada
    [ "$status" -eq 2 ]
}

@test "gpu en la sesión en vivo: aviso en español y sin llamar a supergfxctl" {
    mkdir -p "$RIBBIT_ROOT/run/archiso"
    run "$RIBBIT" gpu integrated
    [ "$status" -eq 1 ]
    [[ $output == *"sesión en vivo"* ]]
    [[ $output != *"Graphics mode change error"* ]]
    ! called "supergfxctl -m Integrated"
}

@test "fan turbo usa el perfil Performance de asusctl" {
    run "$RIBBIT" fan turbo
    [ "$status" -eq 0 ]
    called "asusctl profile set Performance"
    run "$RIBBIT" fan quiet
    called "asusctl profile set Quiet"
    run "$RIBBIT" fan ruidoso
    [ "$status" -eq 2 ]
}

@test "battery 30 y battery abc salen 2" {
    run "$RIBBIT" battery 30
    [ "$status" -eq 2 ]
    run "$RIBBIT" battery abc
    [ "$status" -eq 2 ]
    run "$RIBBIT" battery
    [ "$status" -eq 2 ]
    ! called "asusctl" || false
}

@test "battery 80 usa asusctl" {
    run "$RIBBIT" battery 80
    [ "$status" -eq 0 ]
    called "asusctl battery limit 80"
}

@test "battery 80 sin soporte de asusctl escribe charge_control_end_threshold" {
    export STUB_ASUS_BATT=fail
    b="$RIBBIT_ROOT/sys/class/power_supply/BAT0"; mkdir -p "$b"; echo 100 > "$b/charge_control_end_threshold"
    run "$RIBBIT" battery 80
    [ "$status" -eq 0 ]
    [ "$(cat "$b/charge_control_end_threshold")" = 80 ]
}

@test "battery sin asusctl ni sysfs sale 1" {
    export STUB_ASUS_BATT=fail
    run "$RIBBIT" battery 80
    [ "$status" -eq 1 ]
}
