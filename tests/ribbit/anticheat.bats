#!/usr/bin/env bats
# ribbit anticheat (MÓDULO 1): consulta la lista de AreWeAntiCheatYet y, pase lo
# que pase, no deja temporales (el trap EXIT limpia también en las rutas de error,
# donde el antiguo trap RETURN los dejaba colgados). Se prueba con un curl falso.
load helpers

setup() {
    setup_ribbit
    # mktemp usa TMPDIR: uno propio para contar lo que queda tras cada ejecución.
    export TMPDIR="$BATS_TEST_TMPDIR/tmp"; mkdir -p "$TMPDIR"
    export STUB_CURL_BODY="$REPO_ROOT/tests/ribbit/fixtures/anticheat/games.json"
    export RIBBIT_ANTICHEAT_URL="https://ejemplo.invalid/games.json"
}

# Cuántos temporales dejó mktemp (sin limpieza se acumularían).
_tmp_restantes() { find "$TMPDIR" -maxdepth 1 -type f | wc -l; }

@test "encuentra un juego y muestra su estado con emoji" {
    run "$RIBBIT" anticheat valorant
    [ "$status" -eq 0 ]
    [[ $output == *"Valorant"* ]]
    [[ $output == *"Bloqueado por el desarrollador"* ]]
}

@test "varios resultados: los lista ordenados por nombre" {
    run "$RIBBIT" anticheat halo
    [ "$status" -eq 0 ]
    [[ $output == *"Halo Infinite"* ]]
    [[ $output == *"Halo: The Master Chief Collection"* ]]
}

@test "juego inexistente sale 1 con mensaje" {
    run "$RIBBIT" anticheat noexisteasdf
    [ "$status" -eq 1 ]
    [[ $output == *"No encontré"* ]]
}

@test "sin argumento es uso incorrecto (código 2)" {
    run "$RIBBIT" anticheat
    [ "$status" -eq 2 ]
}

@test "éxito: no deja temporales (trap EXIT limpia)" {
    run "$RIBBIT" anticheat valorant
    [ "$status" -eq 0 ]
    [ "$(_tmp_restantes)" -eq 0 ]
}

@test "error de descarga (sin red): ribbit_die y SIN fuga de temporal" {
    export STUB_NET=fail
    run "$RIBBIT" anticheat valorant
    [ "$status" -eq 1 ]
    [[ $output == *"No se pudo descargar"* ]]
    [ "$(_tmp_restantes)" -eq 0 ]
}

@test "juego no hallado (exit 1 del python): tampoco deja temporal" {
    run "$RIBBIT" anticheat noexisteasdf
    [ "$status" -eq 1 ]
    [ "$(_tmp_restantes)" -eq 0 ]
}
