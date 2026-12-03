#!/usr/bin/env bats
# ranitax-dgpu-run (aprobado por el revisor en Task 1): prime-run solo si hay NVIDIA utilizable.
load helpers

setup() { setup_ribbit; fixture_sistema; RUN="$REPO_ROOT/pkgs/ribbit/ranitax-dgpu-run"; }

@test "con NVIDIA utilizable usa prime-run" {
    run "$RUN" echo hola
    [ "$output" = hola ]
    called "prime-run echo hola"
}

@test "sin el enlace de la dGPU ejecuta el programa tal cual" {
    rm "$RIBBIT_ROOT/dev/dri/ranitax-dgpu"
    run "$RUN" echo hola
    [ "$output" = hola ]
    ! called "prime-run" || false
}

@test "con el módulo NVIDIA sin cargar ejecuta el programa tal cual" {
    rm -r "$RIBBIT_ROOT/proc/driver/nvidia"
    run "$RUN" echo hola
    ! called "prime-run" || false
}

@test "conserva el código de salida y los argumentos con espacios" {
    run "$RUN" bash -c 'echo "$1"; exit 3' _ "a b"
    [ "$status" -eq 3 ]
    [ "$output" = "a b" ]
}
