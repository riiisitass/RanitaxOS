#!/usr/bin/env bats
# ribbit doctor (Task 5).
load helpers

setup() { setup_ribbit; fixture_sistema; export HOME="$BATS_TEST_TMPDIR/home"; mkdir -p "$HOME"; }

@test "sistema sano: todo verde y sale 0" {
    run "$RIBBIT" doctor
    echo "$output"
    [ "$status" -eq 0 ]
    [[ $output != *"🔴"* && $output != *"🟡"* ]]
    [[ $output == *"🟢 GPU del escritorio"* ]]
}

@test "sin NVIDIA da amarillos y sale 0" {
    sin_nvidia
    run "$RIBBIT" doctor
    echo "$output"
    [ "$status" -eq 0 ]
    [[ $output != *"🔴"* ]]
    [[ $output == *"🟡 GPU con PRIME: no aplica"* ]]
    [[ $output == *"🟡 Módulo NVIDIA: no aplica"* ]]
    [[ $output == *"🟡 RTD3: no aplica"* ]]
    ! called "prime-run" || false
}

@test "sin ASUS la línea de asusd sale amarilla" {
    echo "Dell Inc." > "$RIBBIT_ROOT/sys/class/dmi/id/sys_vendor"
    run "$RIBBIT" doctor
    [ "$status" -eq 0 ]
    [[ $output == *"🟡 ASUS (asusd): no aplica"* ]]
}

@test "zram ausente da rojo y sale 1" {
    printf 'Filename\tType\tSize\tUsed\tPriority\n' > "$RIBBIT_ROOT/proc/swaps"
    run "$RIBBIT" doctor
    [ "$status" -eq 1 ]
    [[ $output == *"🔴 zram + swap"* ]]
}

@test "RTD3 lee la dGPU por vendor: activa da amarillo" {
    # La dGPU se busca por vendor 0x10de, no por dirección: se mueve a otra ranura.
    mv "$RIBBIT_ROOT/sys/bus/pci/devices/0000:01:00.0" "$RIBBIT_ROOT/sys/bus/pci/devices/0000:64:00.0"
    echo active > "$RIBBIT_ROOT/sys/bus/pci/devices/0000:64:00.0/power/runtime_status"
    run "$RIBBIT" doctor
    [[ $output == *"🟡 RTD3"*"0000:64:00.0"* ]]
}

@test "RTD3 suspendida da verde" {
    run "$RIBBIT" doctor
    [[ $output == *"🟢 RTD3"* ]]
}

@test "sin --completo no prueba PRIME (no despierta la NVIDIA)" {
    export STUB_PRIME_GLX="AMD Radeon 680M"
    run "$RIBBIT" doctor
    [ "$status" -eq 0 ]
    [[ $output != *"GPU con PRIME"* ]]
    ! called "prime-run" || false
}

@test "--tsv: estado, nombre y detalle separados por tabulador, sin emojis" {
    run "$RIBBIT" doctor --tsv --completo
    echo "$output"
    [ "$status" -eq 0 ]
    [[ $output != *"🟢"* ]]
    while IFS= read -r l; do
        [[ -z $l || $l == "›"* ]] && continue
        [[ $l =~ ^(ok|warn|err)$'\t'[^$'\t']+$'\t'[^$'\t']+$ ]] || { echo "mala línea: $l"; return 1; }
    done <<<"$output"
    [[ $output == *$'ok\tGPU con PRIME\t'* ]]
}

@test "--tsv mantiene el código de salida con errores" {
    printf 'Filename\tType\tSize\tUsed\tPriority\n' > "$RIBBIT_ROOT/proc/swaps"
    run "$RIBBIT" doctor --tsv
    [ "$status" -eq 1 ]
    [[ $output == *$'err\tzram + swap\t'* ]]
}

@test "doctor con opción desconocida es uso incorrecto" {
    run "$RIBBIT" doctor --json
    [ "$status" -eq 2 ]
}

@test "PRIME que no da NVIDIA es rojo" {
    export STUB_PRIME_GLX="AMD Radeon 680M"
    run "$RIBBIT" doctor --completo
    [ "$status" -eq 1 ]
    [[ $output == *"🔴 GPU con PRIME"* ]]
}

@test "servicios caídos (scx_loader, grub-btrfsd) son rojos" {
    export STUB_INACTIVE="scx_loader grub-btrfsd"
    run "$RIBBIT" doctor
    [ "$status" -eq 1 ]
    [[ $output == *"🔴 scx_loader"* && $output == *"🔴 grub-btrfsd"* ]]
}

@test "sin ntsync, sin espacio y sin entrada EFI son rojos" {
    rm "$RIBBIT_ROOT/dev/ntsync"
    export STUB_DF_AVAIL=5000000000 STUB_EFI="BootOrder: 0000
Boot0000* Windows Boot Manager	HD()"
    run "$RIBBIT" doctor
    [ "$status" -eq 1 ]
    [[ $output == *"🔴 ntsync"* && $output == *"🔴 Espacio libre"* && $output == *"🔴 Entrada EFI"* ]]
}

@test "juegos de Steam sin la dGPU dan amarillo con el arreglo" {
    mkdir -p "$HOME/.local/share/Steam"
    cp -r "$BATS_TEST_DIRNAME/fixtures/steam/." "$HOME/.local/share/Steam/"
    sed -i "s|STEAMROOT|$HOME/.local/share/Steam|" "$HOME/.local/share/Steam/steamapps/libraryfolders.vdf"
    run "$RIBBIT" doctor
    [ "$status" -eq 0 ]
    [[ $output == *"🟡 Steam"*"ribbit steam dgpu"* ]]
}

@test "Secure Boot desactivado y sin TPM dan amarillo y salen 0" {
    printf '\0\0\0\0\0' > "$RIBBIT_ROOT/sys/firmware/efi/efivars/SecureBoot-8be4df61-93ca-11d2-aa0d-00e098032b8c"
    rm -f "$RIBBIT_ROOT/dev/tpmrm0"
    run "$RIBBIT" doctor --tsv
    echo "$output"
    [ "$status" -eq 0 ]
    [[ $output == *$'warn\tSecure Boot\t'* ]]
    [[ $output == *$'warn\tTPM 2.0\t'* ]]
}

@test "Firmas de arranque: solo con archivos en sbctl, y en amarillo si falta firmar alguno" {
    run "$RIBBIT" doctor --tsv
    [[ $output != *"Firmas de arranque"* ]]
    mkdir -p "$RIBBIT_ROOT/var/lib/sbctl"
    head -c 240 /dev/zero > "$RIBBIT_ROOT/boot/vmlinuz-x"
    echo '{"/boot/vmlinuz-x": {"file": "/boot/vmlinuz-x", "output_file": "/boot/vmlinuz-x"}}' > "$RIBBIT_ROOT/var/lib/sbctl/files.json"
    pk_propio
    run "$RIBBIT" doctor --tsv
    echo "$output"
    [[ $output == *$'ok	Secure Boot	activo-propio: '* ]]
    [[ $output == *$'warn	Firmas de arranque	1 archivo(s) sin firmar'* ]]
}

@test "salud de interfaz: sin settings y tema aplicable, verde" {
    run "$RIBBIT" doctor
    echo "$output"
    [[ $output == *"🟢 Ajustes de interfaz: sin personalizar"* ]]
    [[ $output == *"🟢 Tema de interfaz: ranitax-tema aplica"* ]]
}

@test "salud de interfaz: settings.json corrupto es rojo y sale 1" {
    mkdir -p "$HOME/.config/ranitax"
    echo '{roto' > "$HOME/.config/ranitax/settings.json"
    run "$RIBBIT" doctor
    echo "$output"
    [ "$status" -eq 1 ]
    [[ $output == *"🔴 Ajustes de interfaz"* ]]
}

@test "salud de interfaz: settings.json válido es verde" {
    mkdir -p "$HOME/.config/ranitax"
    echo '{"appearance":{"mode":"dark"}}' > "$HOME/.config/ranitax/settings.json"
    run "$RIBBIT" doctor
    [ "$status" -eq 0 ]
    [[ $output == *"🟢 Ajustes de interfaz: settings.json válido"* ]]
}

@test "salud de interfaz: si ranitax-tema check falla, rojo con el detalle y sale 1" {
    export STUB_TEMA_RC=1 STUB_TEMA_ERR="no se pudo generar el tema de Hyprland: boom"
    run "$RIBBIT" doctor
    echo "$output"
    [ "$status" -eq 1 ]
    [[ $output == *"🔴 Tema de interfaz"*"boom"* ]]
}

@test "cada línea tiene el formato emoji nombre: detalle" {
    run "$RIBBIT" doctor
    while IFS= read -r l; do
        [[ -z $l || $l == "›"* ]] && continue
        [[ $l =~ ^(🟢|🟡|🔴)\ [^:]+:\ .+ ]] || { echo "mala línea: $l"; return 1; }
    done <<<"$output"
}
