#!/usr/bin/env bash
# Comprueba que la lista curada de la Tienda solo ofrezca cosas que existen:
#   - cada fila «repo» con pacman -Si (repos de RanitaxOS: core, extra, multilib, cachyos, ranitax)
#   - cada fila «flatpak» en Flathub (API pública: solo se consulta el id de la app)
# Uso: bash scripts/verificar-tienda.sh [--sin-red]     (sale 1 si algo no existe)
set -uo pipefail
cd "$(dirname "$0")/.."

curada=pkgs/ribbit/lib/tienda-curada.tsv
red=1
[ "${1:-}" = "--sin-red" ] && red=0
fallos=0

while IFS=$'\t' read -r origen id _; do
    case $origen in
        repo)
            if ! LC_ALL=C pacman -Si "$id" >/dev/null 2>&1; then
                echo "✗ repo: $id no está en los repositorios"
                fallos=$((fallos + 1))
            fi ;;
        flatpak)
            [ "$red" = 1 ] || continue
            code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 15 "https://flathub.org/api/v2/appstream/$id")
            if [ "$code" != 200 ]; then
                echo "✗ flatpak: $id no está en Flathub (HTTP $code)"
                fallos=$((fallos + 1))
            fi ;;
    esac
done < <(grep -v '^#' "$curada")

if [ "$fallos" -gt 0 ]; then
    echo "FALLA: $fallos entrada(s) de la Tienda no existen."
    exit 1
fi
echo "OK: todo lo que ofrece la Tienda existe."
