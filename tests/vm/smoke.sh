#!/usr/bin/env bash
# RanitaxOS: prueba de humo de las apps dentro de la VM (Task 11, criterio 3).
# Uso (en el invitado, por SSH, con la sesión de Hyprland abierta):  bash smoke.sh
# Lanza cada app, espera hasta 60 s a que su ventana aparezca en "hyprctl clients -j" y la cierra.
# Imprime PASS|FAIL|SKIP <app> y sale 1 si alguna falla.
set -uo pipefail

# Por SSH no hay variables de la sesión: se toman de la instancia de Hyprland en marcha.
export XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}
if [[ -z ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
    sig=$(find "$XDG_RUNTIME_DIR/hypr" -mindepth 1 -maxdepth 1 -type d -printf '%T@ %f
' 2>/dev/null |
          sort -rn | head -1 | cut -d' ' -f2)
    [[ -n $sig ]] || { echo "FAIL hyprland (no hay sesión de Hyprland abierta)"; exit 1; }
    export HYPRLAND_INSTANCE_SIGNATURE=$sig
fi
if [[ -z ${WAYLAND_DISPLAY:-} ]]; then
    for s in "$XDG_RUNTIME_DIR"/wayland-*; do
        [[ $s == *.lock ]] && continue
        export WAYLAND_DISPLAY=${s##*/}; break
    done
fi

fallos=0
red=0
ping -c1 -W3 1.1.1.1 >/dev/null 2>&1 && red=1

# Ventanas cuyo class (o initialClass) coincide con la expresión regular.
ventanas() { hyprctl clients -j | jq -r --arg re "$1" '.[] | select((.class + " " + .initialClass) | test($re; "i")) | .address'; }

pids() { hyprctl clients -j | jq -r --arg re "$1" '.[] | select((.class + " " + .initialClass) | test($re; "i")) | .pid'; }

probar() {  # <nombre> <regex de class> <comando...>
    local nombre=$1 re=$2; shift 2
    local cmd=$1
    if ! command -v "$cmd" >/dev/null; then echo "SKIP $nombre (no instalado: $cmd)"; return; fi
    local antes; antes=$(ventanas "$re" | wc -l)
    # Hyprland >= 0.55: los dispatchers son Lua (hl.dsp.exec_cmd), no "dispatch exec".
    hyprctl dispatch "hl.dsp.exec_cmd(\"$*\")" >/dev/null
    local t
    for ((t = 0; t < 60; t++)); do
        if (( $(ventanas "$re" | wc -l) > antes )); then
            echo "PASS $nombre (${t} s)"
            # Se cierra por PID (la forma de cerrar por dirección cambió con los dispatchers Lua).
            local p
            for p in $(pids "$re"); do kill "$p" 2>/dev/null; done
            sleep 2
            pkill -f -- "$cmd" 2>/dev/null
            return
        fi
        sleep 1
    done
    echo "FAIL $nombre (sin ventana en 60 s)"
    fallos=$((fallos + 1))
    pkill -f -- "$cmd" 2>/dev/null
}

probar_red() {  # Heroic y Lutris descargan componentes en el primer arranque.
    if ((red)); then probar "$@"; else echo "SKIP $1 (sin red)"; fi
}

probar kitty     'kitty'                kitty
probar thunar    'thunar'               thunar
probar librewolf 'librewolf'            librewolf
probar rofi      'rofi'                 rofi -show drun
# Steam: la ventana de inicio de sesión (nunca -silent, que no abre ventana).
probar steam     'steam'                steam
probar_red heroic 'heroic'              heroic
probar_red lutris 'lutris'              lutris
probar mangohud  'glxgears'             mangohud glxgears

((fallos == 0))
