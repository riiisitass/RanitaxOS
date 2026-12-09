#!/usr/bin/env bats
# ribbit update (Task 4). Ejecutar en WSL: bats tests/ribbit/
load helpers

setup() { setup_ribbit; }

@test "sin red no crea instantánea" {
    export STUB_NET=fail
    run "$RIBBIT" update
    [ "$status" -eq 1 ]
    [[ $output == *"No hay internet."* ]]
    ! called "snapper" || false
    ! called "pacman" || false
}

@test "con db.lck no crea instantánea" {
    touch "$RIBBIT_ROOT/var/lib/pacman/db.lck"
    run "$RIBBIT" update
    [ "$status" -eq 1 ]
    [[ $output == *"$RIBBIT_ROOT/var/lib/pacman/db.lck"* ]]
    ! called "snapper" || false
    ! called "pacman -Su" || false
}

@test "kernel nuevo sin módulo aborta antes de pacman -Su" {
    export STUB_QU="linux-cachyos 7.3.5-2 -> 7.3.6-1"
    export STUB_INSTALLED="linux-cachyos linux-cachyos-nvidia-open"
    export STUB_SI="linux-cachyos-nvidia-open=7.3.5-2"
    run "$RIBBIT" update
    [ "$status" -eq 1 ]
    [[ $output == *"El módulo NVIDIA para el kernel 7.3.6-1 aún no está publicado. Hoy no se actualiza nada; prueba mañana."* ]]
    ! called "snapper" || false
    ! called "pacman -Su" || false
}

@test "kernel nuevo con módulo de la misma versión actualiza" {
    export STUB_QU="linux-cachyos 7.3.5-2 -> 7.3.6-1"
    export STUB_INSTALLED="linux-cachyos linux-cachyos-nvidia-open"
    export STUB_SI="linux-cachyos-nvidia-open=7.3.6-1"
    run "$RIBBIT" update
    [ "$status" -eq 0 ]
    called "pacman -Su --noconfirm"
}

@test "NVIDIA anterior a Turing (sin nvidia-open, con nouveau): el kernel sube sin pedir ni instalar el módulo" {
    export STUB_QU="linux-cachyos 7.3.5-2 -> 7.3.6-1"
    export STUB_INSTALLED="linux-cachyos"
    export STUB_SI="linux-cachyos-nvidia-open=7.3.5-2"
    run "$RIBBIT" update
    [ "$status" -eq 0 ]
    called "pacman -Su --noconfirm"
    ! grep -E "pacman .*-(S|Si|U) .*nvidia-open" "$CALLS" || false
}

@test "kernel LTS nuevo sin módulo también aborta" {
    export STUB_QU="foo 1-1 -> 1-2;linux-cachyos-lts 6.18.64-1 -> 6.18.65-1"
    export STUB_INSTALLED="linux-cachyos-lts linux-cachyos-lts-nvidia-open"
    export STUB_SI="linux-cachyos-lts-nvidia-open=6.18.64-1"
    run "$RIBBIT" update
    [ "$status" -eq 1 ]
    [[ $output == *"6.18.65-1 aún no está publicado"* ]]
    ! called "pacman -Su" || false
}

@test "orden de llamadas: Sy, Qu, snapper create, Su, paru, flatpak, fwupdmgr" {
    export STUB_QU="foo 1-1 -> 1-2"
    run "$RIBBIT" update
    [ "$status" -eq 0 ]
    run bash -c "grep -oE '^(pacman -Sy|pacman -Qu|snapper .*create|pacman -Su|paru|flatpak|fwupdmgr)' '$CALLS' | sed -E 's/^snapper .*create/snapper create/' | uniq | tr '\n' ','"
    [ "$output" = "pacman -Sy,pacman -Qu,snapper create,pacman -Su,paru,flatpak,fwupdmgr," ]
}

@test "la instantánea se crea en la configuración root con descripción" {
    run "$RIBBIT" update
    called 'snapper -c root create -d ribbit update'
}

@test "si snapper create falla no llama pacman -Su" {
    export STUB_SNAPPER_CREATE=fail
    run "$RIBBIT" update
    [ "$status" -eq 1 ]
    ! called "pacman -Su" || false
}

@test "sin HYPRLAND_INSTANCE_SIGNATURE no llama hyprctl y sale 0" {
    run "$RIBBIT" update
    [ "$status" -eq 0 ]
    ! called "hyprctl" || false
}

@test "con sesión de Hyprland avisa de errores de configuración sin fallar" {
    export HYPRLAND_INSTANCE_SIGNATURE=abc STUB_HYPR_ERRORS="hyprland.conf: línea 3: error"
    run "$RIBBIT" update
    [ "$status" -eq 0 ]
    called "hyprctl configerrors"
    [[ $output == *"línea 3"* ]]
}

@test "fwupdmgr sin actualizaciones (código 2) no es un error" {
    export STUB_FWUPD_RC=2
    run "$RIBBIT" update
    [ "$status" -eq 0 ]
}

@test "--from con repo sin firma sale 1" {
    usb="$BATS_TEST_TMPDIR/usb"; mkdir -p "$usb"; touch "$usb/ranitax.db"
    run "$RIBBIT" update --from "$usb"
    [ "$status" -eq 1 ]
    [[ $output == *"no está firmado"* ]]
    ! called "snapper" || false
    ! called "pacman -Su" || false
}

@test "--from con repo firmado no necesita red y usa SigLevel Required" {
    export STUB_NET=fail
    usb="$BATS_TEST_TMPDIR/usb"; mkdir -p "$usb"; touch "$usb/ranitax.db" "$usb/ranitax.db.sig"
    run "$RIBBIT" update --from "$usb"
    [ "$status" -eq 0 ]
    conf=$(grep -oE 'pacman --config [^ ]+ -Su' "$CALLS" | awk '{print $3}')
    [ -n "$conf" ]
    called "pacman --config $conf -Su --noconfirm"
    ! called "paru" || false
}

@test "--from sin carpeta es uso incorrecto (código 2)" {
    run "$RIBBIT" update --from
    [ "$status" -eq 2 ]
}

@test "--from: borra el pacman.conf temporal al terminar (sin fuga)" {
    usb="$BATS_TEST_TMPDIR/usb"; mkdir -p "$usb"; touch "$usb/ranitax.db" "$usb/ranitax.db.sig"
    run "$RIBBIT" update --from "$usb"
    [ "$status" -eq 0 ]
    conf=$(grep -oE 'pacman --config [^ ]+' "$CALLS" | awk '{print $3}' | head -1)
    [ -n "$conf" ]
    [ ! -e "$conf" ]
}

@test "--from: borra el temporal aun si la actualización falla (snapper)" {
    export STUB_SNAPPER_CREATE=fail
    usb="$BATS_TEST_TMPDIR/usb"; mkdir -p "$usb"; touch "$usb/ranitax.db" "$usb/ranitax.db.sig"
    run "$RIBBIT" update --from "$usb"
    [ "$status" -eq 1 ]
    conf=$(grep -oE 'pacman --config [^ ]+' "$CALLS" | awk '{print $3}' | head -1)
    [ -n "$conf" ]
    [ ! -e "$conf" ]
}

@test "--progreso: solo líneas TSV conocidas y termina en «fin ok»" {
    export STUB_QU="foo 1-1 -> 1-2"
    run "$RIBBIT" update --progreso
    [ "$status" -eq 0 ]
    run bash -c "printf '%s\n' \"\$1\" | grep -vE \$'^(paso\t(buscar|instantanea|paquetes|flatpak|firmware|fin)\t.+|log\t.*|aviso\t.+|fin\t(ok|err)\t.+)\$'" _ "$output"
    [ -z "$output" ]
    run "$RIBBIT" update --progreso
    [ "${lines[-1]}" = $'fin\tok\tSistema actualizado.' ]
    [[ $output == *$'paso\tinstantanea\t'* ]]
    [[ $output == *$'aviso\tLos paquetes de AUR se actualizan desde la terminal'* ]]
    ! called "paru" || false
}

@test "--progreso: un error termina en «fin err» con código 1" {
    export STUB_NET=fail
    run "$RIBBIT" update --progreso
    [ "$status" -eq 1 ]
    [ "${lines[-1]}" = $'fin\terr\tNo hay internet. Conéctate a una red para buscar actualizaciones.' ]
}

@test "--progreso: la salida de pacman sale como «log»" {
    export STUB_SY_OUT="sincronizando core"
    run "$RIBBIT" update --progreso
    [[ $output == *$'log\tsincronizando core'* ]]
}

@test "en la sesión en vivo no crea instantánea y avisa" {
    mkdir -p "$RIBBIT_ROOT/run/archiso"
    run "$RIBBIT" update
    [ "$status" -eq 0 ]
    ! called "snapper" || false
    called "pacman -Su --noconfirm"
    [[ $output == *"Sesión en vivo: sin instantánea."* ]]
}

@test "pacman -Sy colgado (red que no responde): se corta solo y lo dice, sin instantánea" {
    export STUB_SY_SLEEP=20 RIBBIT_SYNC_TIMEOUT=1
    run timeout 30 "$RIBBIT" update --progreso
    [ "$status" -eq 1 ]
    [[ ${lines[-1]} == $'fin\terr\t'*"no respondieron a tiempo"* ]]
    ! called "snapper" || false
    ! called "pacman -Su" || false
}

@test "--progreso: si la interfaz cancela (muere el sh que lanzó pkexec), ribbit termina y corta pacman" {
    export STUB_SY_SLEEP=60 RIBBIT_SYNC_TIMEOUT=120
    bash -c '"$1" update --progreso >/dev/null 2>&1 & wait' _ "$RIBBIT" 3>&- &
    local padre=$!
    for _ in $(seq 50); do [[ -s $CALLS.sy.pid ]] && break; sleep 0.1; done
    [ -s "$CALLS.sy.pid" ]
    local pac
    pac=$(cat "$CALLS.sy.pid")
    kill -0 "$pac"
    kill "$padre"
    for _ in $(seq 60); do kill -0 "$pac" 2>/dev/null || break; sleep 0.1; done
    ! kill -0 "$pac" 2>/dev/null || false
    ! called "pacman -Su" || false
}
