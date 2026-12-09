#!/usr/bin/env bats
# ribbit ia: motor de IA local según la gráfica y modelo según la memoria.

load helpers
bats_require_minimum_version 1.5.0

setup() {
    setup_ribbit
    unset STUB_INSTALLED STUB_PACMAN_FAIL STUB_NET
    mkdir -p "$RIBBIT_ROOT/proc"
}

# memoria total en GiB
ram() { printf 'MemTotal:       %d kB\nMemFree:        1000 kB\n' "$(($1 * 1048576))" > "$RIBBIT_ROOT/proc/meminfo"; }
# gráfica: <carpeta pci> <vendor>
gpu() {
    mkdir -p "$RIBBIT_ROOT/sys/bus/pci/devices/$1"
    echo "$2" > "$RIBBIT_ROOT/sys/bus/pci/devices/$1/vendor"
    echo 0x030000 > "$RIBBIT_ROOT/sys/bus/pci/devices/$1/class"
}
campo() { grep -P "^campo\t$1\t" <<<"$output" | cut -f3; }
modelo() { grep -P '^modelo\t' <<<"$output" | cut -f2; }

@test "ia: equipo con 2 GB no recomienda ningún modelo" {
    ram 2
    run "$RIBBIT" ia recomendar --tsv
    [ "$status" -eq 0 ]
    [ "$(modelo)" = ninguno ]
}

@test "ia: 4 GB → qwen2.5:0.5b, 6 GB → 1.5b, 16 GB → 7b" {
    ram 4;  run "$RIBBIT" ia recomendar --tsv; [ "$(modelo)" = qwen2.5:0.5b ]
    ram 6;  run "$RIBBIT" ia recomendar --tsv; [ "$(modelo)" = qwen2.5:1.5b ]
    ram 8;  run "$RIBBIT" ia recomendar --tsv; [ "$(modelo)" = qwen2.5:1.5b ]
    ram 16; run "$RIBBIT" ia recomendar --tsv; [ "$(modelo)" = qwen2.5:7b ]
}

@test "ia: gráfica con 8 GB de video sube al modelo grande aunque haya 8 GB de memoria" {
    ram 8
    gpu 0000:03:00.0 0x1002
    mkdir -p "$RIBBIT_ROOT/sys/class/drm/card1/device"
    echo $((8 * 1073741824)) > "$RIBBIT_ROOT/sys/class/drm/card1/device/mem_info_vram_total"
    run "$RIBBIT" ia estado --tsv
    [ "$(campo vram)" = 8 ]
    [ "$(modelo)" = qwen2.5:7b ]
}

@test "ia: el paquete del motor sigue a la gráfica (NVIDIA → cuda, AMD/Intel → vulkan, sin gráfica → CPU)" {
    ram 8
    run "$RIBBIT" ia estado --tsv
    [ "$(campo gpu)" = ninguna ]; [ "$(campo paquete)" = ollama ]
    gpu 0000:00:02.0 0x8086
    run "$RIBBIT" ia estado --tsv
    [ "$(campo gpu)" = intel ]; [ "$(campo paquete)" = ollama-vulkan ]
    gpu 0000:01:00.0 0x10de
    run "$RIBBIT" ia estado --tsv
    [ "$(campo gpu)" = nvidia ]; [ "$(campo paquete)" = ollama-cuda ]
}

@test "ia estado: informa el motor instalado" {
    ram 8
    export STUB_INSTALLED="ollama-vulkan"
    run "$RIBBIT" ia estado --tsv
    [ "$(campo motor)" = ollama-vulkan ]
}

@test "ia instalar: instala la variante de la gráfica y no deja ollama.service corriendo" {
    ram 16
    gpu 0000:01:00.0 0x10de
    run "$RIBBIT" ia instalar
    [ "$status" -eq 0 ]
    called "pacman -S --needed --noconfirm ollama-cuda"
    called "systemctl disable --now ollama.service"
}

@test "ia instalar --progreso: solo líneas TSV en la salida y fin ok" {
    ram 8
    run --separate-stderr "$RIBBIT" ia instalar --progreso
    [ "$status" -eq 0 ]
    ! grep -vP '^(paso|aviso|fin)\t' <<<"$output" || false
    [ "$(tail -1 <<<"$output" | cut -f1,2)" = "$(printf 'fin\tok')" ]
}

@test "ia instalar: cambia de variante si había otra (Ollama no admite dos)" {
    ram 8
    gpu 0000:00:02.0 0x8086
    export STUB_INSTALLED="ollama"
    run "$RIBBIT" ia instalar
    [ "$status" -eq 0 ]
    called "pacman -Rns --noconfirm ollama"
    called "pacman -S --needed --noconfirm ollama-vulkan"
}

@test "ia instalar: ya instalada, no toca pacman ni la red" {
    ram 8
    export STUB_INSTALLED="ollama"
    run "$RIBBIT" ia instalar
    [ "$status" -eq 0 ]
    ! called "pacman -S" || false
    ! called "curl" || false
}

@test "ia instalar: sin red falla con un mensaje claro" {
    ram 8
    export STUB_NET=no
    run "$RIBBIT" ia instalar
    [ "$status" -eq 1 ]
    [[ $output == *"Sin conexión"* ]]
    ! called "pacman -S" || false
}

@test "ia instalar: en el live con NVIDIA instala el motor de procesador, nunca cuda (iría a la memoria)" {
    ram 16
    gpu 0000:01:00.0 0x10de
    mkdir -p "$RIBBIT_ROOT/run/archiso"
    printf 'MemTotal: 16777216 kB\nMemAvailable: 12582912 kB\n' > "$RIBBIT_ROOT/proc/meminfo"
    export RIBBIT_IA_LIBRE_MB=12000
    run "$RIBBIT" ia instalar
    [ "$status" -eq 0 ]
    called "pacman -S --needed --noconfirm ollama"
    ! called "pacman -S --needed --noconfirm ollama-cuda" || false
    run "$RIBBIT" ia recomendar --tsv
    [ "$(cut -f2 <<<"$output")" = "qwen2.5:1.5b" ]
}

@test "ia instalar: en el live cuenta la memoria disponible, no solo el overlay (comparten la RAM)" {
    ram 4
    mkdir -p "$RIBBIT_ROOT/run/archiso"
    # overlay con 3 GB libres, pero solo 2,2 GB de memoria disponible: tras la reserva de 2 GB no cabe
    printf 'MemTotal: 4194304 kB\nMemAvailable: 2306867 kB\n' > "$RIBBIT_ROOT/proc/meminfo"
    export RIBBIT_IA_LIBRE_MB=3000
    run "$RIBBIT" ia instalar
    [ "$status" -eq 1 ]
    [[ $output == *"Sesión en vivo"* ]]
    ! called "pacman -S" || false
    ! called "curl" || false
}

@test "ia instalar: sin espacio en disco avisa antes de tocar pacman" {
    ram 8
    export RIBBIT_IA_LIBRE_MB=100
    run "$RIBBIT" ia instalar
    [ "$status" -eq 1 ]
    [[ $output == *"No hay espacio"* ]]
    ! called "pacman -S" || false
}

@test "ia instalar: con espacio suficiente sigue igual" {
    ram 8
    export RIBBIT_IA_LIBRE_MB=50000
    run "$RIBBIT" ia instalar
    [ "$status" -eq 0 ]
    called "pacman -S --needed --noconfirm ollama"
}

@test "ia instalar: en el live lee la lista de paquetes antes (archiso la borra) y no actualiza el resto" {
    ram 8
    mkdir -p "$RIBBIT_ROOT/run/archiso"
    printf 'MemTotal: 8388608 kB\nMemAvailable: 6291456 kB\n' > "$RIBBIT_ROOT/proc/meminfo"
    export RIBBIT_IA_LIBRE_MB=6000
    run "$RIBBIT" ia instalar
    [ "$status" -eq 0 ]
    [ "$(grep -n 'pacman -Sy$' "$CALLS" | cut -d: -f1)" -lt "$(grep -n 'pacman -S --needed' "$CALLS" | cut -d: -f1)" ]
    ! called "pacman -Syu" || false
}

@test "ia instalar: en el live sin lista de paquetes falla con un mensaje claro" {
    ram 8
    mkdir -p "$RIBBIT_ROOT/run/archiso"
    printf 'MemTotal: 8388608 kB\nMemAvailable: 6291456 kB\n' > "$RIBBIT_ROOT/proc/meminfo"
    export RIBBIT_IA_LIBRE_MB=6000 STUB_SY_RC=1
    run "$RIBBIT" ia instalar
    [ "$status" -eq 1 ]
    [[ $output == *"lista de paquetes"* ]]
    ! called "pacman -S --needed" || false
}

@test "ia instalar: instalado con listas viejas pone al día todo junto (nunca -Sy solo)" {
    ram 8
    export STUB_PACMAN_FAIL=-S
    run "$RIBBIT" ia instalar
    [ "$status" -eq 0 ]
    called "pacman -Syu --needed --noconfirm ollama"
    ! grep -qx 'pacman -Sy' "$CALLS" || false
}

@test "ia quitar: desinstala la variante instalada" {
    ram 8
    export STUB_INSTALLED="ollama-rocm"
    run "$RIBBIT" ia quitar
    [ "$status" -eq 0 ]
    called "pacman -Rns --noconfirm ollama-rocm"
}

@test "ia: orden desconocida es uso incorrecto" {
    run "$RIBBIT" ia volar
    [ "$status" -eq 2 ]
}
