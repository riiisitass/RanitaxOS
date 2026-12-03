#!/usr/bin/env bash
# RanitaxOS: RAM en reposo según el protocolo de §7 del diseño (Task 11 / criterio 8).
# Uso (en el invitado, recién iniciada la sesión):  bash ram.sh [espera_en_segundos]
# Espera 300 s, toma "free -m" tres veces cada 10 s e imprime la mediana de "used"
# (en procps-ng: total - free - buff/cache, es decir, sin contar la caché).
set -euo pipefail
espera=${1:-300}
echo "Esperando ${espera} s a que el sistema quede en reposo..." >&2
sleep "$espera"
m=()
for i in 1 2 3; do
    m+=("$(free -m | awk '/^Mem:/{print $3}')")
    ((i < 3)) && sleep 10
done
echo "Medidas (MB): ${m[*]}" >&2
printf '%s\n' "${m[@]}" | sort -n | sed -n 2p
