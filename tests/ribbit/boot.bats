#!/usr/bin/env bats
# ribbit boot-repair (Task 5).
load helpers

setup() { setup_ribbit; fixture_sistema; }

@test "RanitaxOS segunda: la pone primera" {
    export STUB_EFI="BootOrder: 0000,0001
Boot0000* Windows Boot Manager	HD()
Boot0001* RanitaxOS	HD()"
    run "$RIBBIT" boot-repair
    [ "$status" -eq 0 ]
    called "efibootmgr -o 0001,0000"
}

@test "RanitaxOS última de tres: la pone primera y conserva el resto" {
    export STUB_EFI="BootOrder: 0000,0002,0003
Boot0000* Windows Boot Manager	HD()
Boot0002* UEFI USB	PciRoot()
Boot0003* RanitaxOS	HD()"
    run "$RIBBIT" boot-repair
    [ "$status" -eq 0 ]
    called "efibootmgr -o 0003,0000,0002"
}

@test "RanitaxOS ya primera: no cambia nada" {
    run "$RIBBIT" boot-repair
    [ "$status" -eq 0 ]
    ! called "efibootmgr -o" || false
}

@test "sin entrada RanitaxOS explica F8 y sale 1" {
    export STUB_EFI="BootOrder: 0000
Boot0000* Windows Boot Manager	HD()"
    run "$RIBBIT" boot-repair
    [ "$status" -eq 1 ]
    [[ $output == *"F8"* ]]
    ! called "efibootmgr -o" || false
}

@test "sin EFI sale 1" {
    rm -rf "$RIBBIT_ROOT/sys/firmware/efi"
    run "$RIBBIT" boot-repair
    [ "$status" -eq 1 ]
}
