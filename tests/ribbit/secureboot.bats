#!/usr/bin/env bats
# ribbit secureboot: estado, firmas y activación con sbctl (stub).

load helpers

setup() {
    setup_ribbit
    fixture_sistema
    EV="$RIBBIT_ROOT/sys/firmware/efi/efivars"
    mkdir -p "$RIBBIT_ROOT/boot/efi/EFI/RanitaxOS"
    pe_falso "$RIBBIT_ROOT/boot/efi/EFI/RanitaxOS/grubx64.efi"
    pe_falso "$RIBBIT_ROOT/boot/vmlinuz-linux-cachyos"
}

# PE32+ mínimo sin firma (tabla de certificados en 0).
pe_falso() {
    head -c 240 /dev/zero > "$1"
    printf '\x40' | dd of="$1" bs=1 seek=60 conv=notrunc status=none
    printf 'PE\0\0' | dd of="$1" bs=1 seek=64 conv=notrunc status=none
    printf '\x0b\x02' | dd of="$1" bs=1 seek=88 conv=notrunc status=none
}
efivar() {  # <nombre> <0|1>
    local f="$EV/$1-8be4df61-93ca-11d2-aa0d-00e098032b8c"
    if (($2)); then printf '\0\0\0\0\1' > "$f"; else printf '\0\0\0\0\0' > "$f"; fi
}
modo_setup() { efivar SetupMode 1; efivar SecureBoot 0; }
line_calls() { grep -nF -- "$1" "$CALLS" | head -1 | cut -d: -f1; }
registrar() {
    mkdir -p "$RIBBIT_ROOT/var/lib/sbctl"
    printf '{"%s": {"file": "%s", "output_file": "%s"}}' "$1" "$1" "$1" > "$RIBBIT_ROOT/var/lib/sbctl/files.json"
}

@test "sin UEFI: sin-uefi" {
    rm -rf "$RIBBIT_ROOT/sys/firmware/efi"
    run "$RIBBIT" secureboot --tsv
    [ "$status" -eq 0 ]
    [[ ${lines[0]} == $'estado\tsin-uefi\t'* ]]
}

@test "modo Setup: modo-setup" {
    modo_setup
    run "$RIBBIT" secureboot --tsv
    [[ ${lines[0]} == $'estado\tmodo-setup\t'* ]]
}

@test "Secure Boot apagado: desactivado" {
    efivar SecureBoot 0
    run "$RIBBIT" secureboot --tsv
    [[ ${lines[0]} == $'estado\tdesactivado\t'* ]]
}

@test "activo: propio solo si el PK enrolado es el de sbctl" {
    run "$RIBBIT" secureboot --tsv
    [[ ${lines[0]} == $'estado\tactivo-ajeno\t'* ]]
    registrar /boot/vmlinuz-linux-cachyos
    run "$RIBBIT" secureboot --tsv
    [[ ${lines[0]} == $'estado\tactivo-ajeno\t'* ]]
    pk_propio
    run "$RIBBIT" secureboot --tsv
    [[ ${lines[0]} == $'estado\tactivo-propio\t'* ]]
    printf '00000000-0000-0000-0000-000000000000' > "$RIBBIT_ROOT/var/lib/sbctl/GUID"
    run "$RIBBIT" secureboot --tsv
    [[ ${lines[0]} == $'estado\tactivo-ajeno\t'* ]]
}

@test "apagado con las llaves propias ya enroladas: lo dice el texto" {
    efivar SecureBoot 0
    pk_propio
    run "$RIBBIT" secureboot --tsv
    [[ ${lines[0]} == $'estado\tdesactivado\t'*"ya están enroladas"* ]]
}

@test "--tsv lista los archivos de sbctl con su firma" {
    registrar /boot/vmlinuz-linux-cachyos
    run "$RIBBIT" secureboot --tsv
    echo "$output"
    [ "$status" -eq 0 ]
    [ "${lines[1]}" = $'archivo\t/boot/vmlinuz-linux-cachyos\tsin-firmar' ]
    sbctl sign /boot/vmlinuz-linux-cachyos
    run "$RIBBIT" secureboot --tsv
    [ "${lines[1]}" = $'archivo\t/boot/vmlinuz-linux-cachyos\tfirmado' ]
}

@test "activar fuera del modo Setup: fin err y no toca el firmware" {
    run "$RIBBIT" secureboot activar --progreso
    echo "$output"
    [ "$status" -eq 1 ]
    [[ ${lines[-1]} == $'fin\terr\t'*"modo Setup"* ]]
    ! called "sbctl" || false
}

@test "activar en modo Setup: llaves, enrola con -m, firma y verifica" {
    modo_setup
    run "$RIBBIT" secureboot activar --progreso
    echo "$output"; calls
    [ "$status" -eq 0 ]
    [ "${lines[-1]}" = $'fin\tok\tReinicia y activa Secure Boot en la BIOS' ]
    local l
    for l in "${lines[@]}"; do [[ $l =~ ^(paso|log|aviso|fin)$'\t' ]] || { echo "mala línea: $l"; return 1; }; done
    [ "$(grep -c '^paso' <<<"$output")" -eq 4 ]
    [ "$(calls | sed -n 1p)" = "sbctl create-keys" ]
    [ "$(calls | sed -n 2p)" = "sbctl enroll-keys -m" ]
    called "sbctl sign -s /boot/efi/EFI/RanitaxOS/grubx64.efi"
    called "sbctl sign -s /boot/vmlinuz-linux-cachyos"
    called "sbctl sign-all"
    ! called "sbctl sign -s /boot/efi/EFI/BOOT/BOOTX64.EFI" || false
}

@test "activar quita el atributo inmutable de las llaves que ya existen antes de enrolar" {
    modo_setup
    : > "$EV/KEK-8be4df61-93ca-11d2-aa0d-00e098032b8c"
    : > "$EV/db-d719b2cb-3d3a-4596-a3bc-dad00e67656f"
    run "$RIBBIT" secureboot activar --progreso
    calls
    [ "$status" -eq 0 ]
    [ "$(line_calls "chattr -i $EV/KEK-")" -lt "$(line_calls "sbctl enroll-keys")" ]
    called "chattr -i $EV/db-d719b2cb"
    ! called "chattr -i $EV/SetupMode" || false
}

@test "activar con llaves ya creadas no las vuelve a crear" {
    modo_setup
    mkdir -p "$RIBBIT_ROOT/var/lib/sbctl/keys"
    run "$RIBBIT" secureboot activar --progreso
    [ "$status" -eq 0 ]
    ! called "sbctl create-keys" || false
}

@test "si enrolar falla: fin err y no firma" {
    modo_setup
    export STUB_SBCTL_FAIL=enroll-keys
    run "$RIBBIT" secureboot activar --progreso
    [ "$status" -eq 1 ]
    [[ ${lines[-1]} == $'fin\terr\t'* ]]
    ! called "sbctl sign" || false
}

@test "opciones desconocidas salen con 2" {
    run "$RIBBIT" secureboot --otra
    [ "$status" -eq 2 ]
    run "$RIBBIT" secureboot activar --otra
    [ "$status" -eq 2 ]
}
