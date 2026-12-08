#!/usr/bin/env bash
# Carga la interfaz con Quickshell de verdad (WSLg o cualquier sesión Wayland) y resume lo que dice el log.
# qmllint sin quickshell solo ve la sintaxis; esto en cambio compila todos los QML y avisa de los errores
# que impiden cargar (p. ej. «Property value set multiple times», tipos que no existen, imports faltantes).
#
# Uso (WSL con quickshell, qt6-multimedia, qt6-multimedia-ffmpeg y qt6-svg instalados):
#   bash tests/interfaz/cargar-interfaz.sh [segundos]
# Sale 1 si la configuración no carga o si aparece un error de QML (TypeError, ReferenceError, binding…).
# Los avisos del entorno (sin layer-shell, sin Hyprland, sin PipeWire, sin imágenes del sistema) se ignoran.
#
# Los paneles perezosos (LazyLoader) no se compilan hasta abrirse. Para probarlos:
#   CARGAR_AJUSTES='{"gaming":{"consoleMode":true}}'   ajustes de prueba (en un HOME temporal)
#   CARGAR_IPC='shell consoleMode;shell personalizePage games'   llamadas IPC a mitad de la carga
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SRC="$ROOT/pkgs/ranitax-interfaz/files/ranitax"
SECS="${1:-45}"

command -v qs >/dev/null || { echo "qs no está instalado (pacman -S quickshell)" >&2; exit 2; }
[ -n "${WAYLAND_DISPLAY:-}" ] || { echo "Hace falta una sesión Wayland (WSLg la trae)" >&2; exit 2; }

# Se copia fuera de /mnt/c: leer 120+ QML por 9p tarda más que la espera
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cp -r "$SRC" "$tmp/ranitax"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/mnt/wslg/runtime-dir}"
# los programas de la interfaz que viven en el repo (ranitax-juegos, ranitax-mando…) van primero
export PATH="$ROOT/pkgs/ranitax-interfaz/bin:$ROOT/pkgs/ribbit:$PATH"
# HOME temporal: nunca se tocan los ajustes reales del usuario
export XDG_CONFIG_HOME="$tmp/config" XDG_STATE_HOME="$tmp/state" XDG_CACHE_HOME="$tmp/cache"
mkdir -p "$XDG_CONFIG_HOME/ranitax"
[ -n "${CARGAR_AJUSTES:-}" ] && printf '%s
' "$CARGAR_AJUSTES" > "$XDG_CONFIG_HOME/ranitax/settings.json"
timeout "$SECS" qs -p "$tmp/ranitax" > "$tmp/qs.log" 2>&1 &
qspid=$!
if [ -n "${CARGAR_IPC:-}" ]; then
    sleep $((SECS * 2 / 3))
    IFS=';' read -ra llamadas <<< "$CARGAR_IPC"
    for l in "${llamadas[@]}"; do
        # shellcheck disable=SC2086
        qs -p "$tmp/ranitax" ipc call $l >> "$tmp/ipc.log" 2>&1 || echo "IPC falló: $l" >> "$tmp/qs.log"
        sleep 2
    done
fi
wait "$qspid"

limpio="$(sed 's/\x1b\[[0-9;]*m//g' "$tmp/qs.log")"
ambiente='layershell|hyprland|HYPRLAND|pipewire|Network will not work|brightnessctl|Cannot open: file:///usr/share|wl_egl_window|eglSwapBuffers|org.bluez|dropped operation|built against Qt|Dropped Escape'
errores="$(echo "$limpio" | grep -E 'IPC falló|ERROR|TypeError|ReferenceError|Unable to assign|Binding loop|is not a type|unavailable|Cannot read property|Property value set' | grep -vE "$ambiente" || true)"

echo "$limpio" | grep -vE ' INFO|^$' | grep -vE "$ambiente" | cut -c1-240 | sort | uniq -c | sort -rn | head -40
# respuestas de las llamadas IPC (p. ej. «assistant last»)
if [ -s "$tmp/ipc.log" ]; then sed 's/^/IPC> /' "$tmp/ipc.log" | cut -c1-400; fi
if echo "$limpio" | grep -q 'Failed to load configuration' || [ -n "$errores" ]; then
    echo "FALLA: la interfaz tiene errores de QML (arriba)."
    exit 1
fi
echo "OK: la interfaz carga sin errores de QML."
