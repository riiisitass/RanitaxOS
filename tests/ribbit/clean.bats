#!/usr/bin/env bats
# ribbit clean (Task 4).
load helpers

setup() { setup_ribbit; }

@test "llama paccache -rk2, journalctl y snapper cleanup number" {
    run "$RIBBIT" clean
    [ "$status" -eq 0 ]
    called "paccache -rk2"
    called "journalctl --vacuum-time=2weeks"
    called "snapper -c root cleanup number"
}

@test "sin huérfanos sale 0 y no llama pacman -Rns" {
    run "$RIBBIT" clean
    [ "$status" -eq 0 ]
    ! called "pacman -Rns" || false
}

@test "con huérfanos los quita" {
    export STUB_ORPHANS="libfoo libbar"
    run "$RIBBIT" clean
    [ "$status" -eq 0 ]
    called "pacman -Rns --noconfirm libfoo libbar"
}
