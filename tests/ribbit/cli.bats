#!/usr/bin/env bats
# ribbit: despachador (Task 4).
load helpers

setup() { setup_ribbit; }

@test "sin argumentos lista los subcomandos en español" {
    run "$RIBBIT"
    [ "$status" -eq 0 ]
    [[ $output == *"update"* && $output == *"clean"* && $output == *"rollback"* ]]
    [[ $output == *"Uso"* ]]
}

@test "subcomando desconocido sale 2" {
    run "$RIBBIT" volar
    [ "$status" -eq 2 ]
}

@test "sin TTY no imprime colores" {
    export STUB_NET=fail
    run "$RIBBIT" update
    [[ $output != *$'\e['* ]]
}

@test "si sudo no da root, no se relanza en bucle (sale 1)" {
    export RIBBIT_NO_ROOT=0
    run timeout 10 "$RIBBIT" clean
    [ "$status" -eq 1 ]
    [ "$(grep -c '^sudo ' "$CALLS")" -eq 1 ]
}
