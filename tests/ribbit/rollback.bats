#!/usr/bin/env bats
# ribbit rollback (Task 4).
load helpers

setup() { setup_ribbit; export STUB_SNAPSHOTS="1 2 42"; }

@test "desde instantánea 42 llama snapper rollback y grub-mkconfig" {
    export STUB_FINDMNT="ro,relatime,subvol=/@snapshots/42/snapshot"
    run "$RIBBIT" rollback
    [ "$status" -eq 0 ]
    called "snapper -c root --ambit classic rollback"
    called "grub-mkconfig -o $RIBBIT_ROOT/boot/grub/grub.cfg"
    [[ $output == *"Listo. Reinicia para volver a la instantánea 42."* ]]
}

@test "id inexistente sale 1 y no llama rollback" {
    run "$RIBBIT" rollback 99
    [ "$status" -eq 1 ]
    ! called "rollback" || false
    ! called "grub-mkconfig" || false
}

@test "id no numérico es uso incorrecto" {
    run "$RIBBIT" rollback abc
    [ "$status" -eq 2 ]
    ! called "grub-mkconfig" || false
}

@test "sin argumentos en arranque normal lista y espera id" {
    run bash -c "'$RIBBIT' rollback < /dev/null"
    [ "$status" -eq 1 ]
    [[ $output == *"42"* ]]
    [[ $output == *"pacman -Syu (42)"* ]]
    ! called "grub-mkconfig" || false
}

@test "snapshots --tsv: id, fecha sin segundos, tipo y descripción; sin la 0" {
    run "$RIBBIT" snapshots --tsv
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = $'1\t2026-12-02 10:00\tpre\tpacman -Syu (1)' ]
    [ "${#lines[@]}" -eq 3 ]
    [[ $output != *"current"* ]]
}

@test "snapshots con opción desconocida es uso incorrecto" {
    run "$RIBBIT" snapshots --json
    [ "$status" -eq 2 ]
}

@test "sin argumentos y eligiendo 2 hace la vuelta atrás a la 2" {
    run bash -c "echo 2 | '$RIBBIT' rollback"
    [ "$status" -eq 0 ]
    called "snapper -c root --ambit classic rollback 2"
    called "grub-mkconfig"
    [[ $output == *"Listo. Reinicia para volver a la instantánea 2."* ]]
}
