#!/usr/bin/env bash
# RanitaxOS: CPU media y memoria de la interfaz (qs) y de Hyprland, para comparar antes y después.
# Uso (en el invitado, con la sesión abierta):  bash medir.sh [segundos]   (por defecto 30)
# CPU = media de top cada 5 s (100 % = un núcleo); RSS en MB al final; RAM usada del sistema (sin caché).
set -euo pipefail
dur=${1:-30}
q=$(pgrep -x qs | head -1) || { echo "qs no está en marcha" >&2; exit 1; }
h=$(pgrep -x Hyprland | head -1) || { echo "Hyprland no está en marcha" >&2; exit 1; }
top -b -d 5 -n $((dur / 5 + 1)) -p "$q,$h" | awk '
    $1 ~ /^[0-9]+$/ { cpu[$NF] += $9; n[$NF]++ }
    END { for (k in cpu) printf "%-9s cpu_media=%5.1f%%\n", k, cpu[k] / n[k] }'
for p in "$q" "$h"; do
    printf '%-9s rss=%d MB\n' "$(cat /proc/"$p"/comm)" "$(($(awk '/^VmRSS/{print $2}' /proc/"$p"/status) / 1024))"
done
free -m | awk '/^Mem:/{printf "sistema   ram_usada=%d MB de %d MB\n", $3, $2}'
