#!/usr/bin/env bash
# RanitaxOS: valida la configuración que instalan los paquetes ranitax-*.
# Uso (dentro de WSL, desde la raíz del repo): bash tests/config/validate.sh
# Cada comprobación se salta si todavía no existen sus archivos. Sale con 0 solo si todo pasa.
set -uo pipefail
cd "$(dirname "$0")/../.." || exit 1
shopt -s nullglob globstar

fallos=0
ok()    { printf 'OK    %s\n' "$*"; }
falla() { printf 'FALLA %s\n' "$*"; fallos=$((fallos + 1)); }

# Paleta (Global Constraints): únicos colores permitidos en los temas.
PALETA='1a1b26 24283b 2f344d 565f89 a9b1d6 c0caf5 9ece6a b2e07f 8ec45a c3e894 5f8a39 eef2ff 7aa2f7 e0af68 f7768e'

# 1. Reglas udev
for f in pkgs/*/root/**/rules.d/*.rules; do
    if out=$(udevadm verify "$f" 2>&1); then ok "udev $f"; else falla "udev $f: $out"; fi
done

# 2. Paleta en los archivos de tema (#rrggbb y #rrggbbaa; se compara el color sin la transparencia)
for f in pkgs/ranitax-{desktop,branding,sddm-theme}/root/**/*.{css,rasi,conf,jsonc,qml,toml,ini,kvconfig,svg}; do
    malos=$(grep -oiE '#[0-9a-f]{6}([0-9a-f]{2})?\b' "$f" | cut -c2-7 | tr 'A-F' 'a-f' | sort -u |
            while read -r c; do [[ " $PALETA " == *" $c "* ]] || echo "#$c"; done | tr '\n' ' ')
    if [[ -z $malos ]]; then ok "paleta $f"; else falla "paleta $f: fuera de la paleta: $malos"; fi
done

# 3. Hyprland (flag verificado en docs/hechos-verificados.md)
for f in pkgs/*/root/**/hypr/hyprland.conf; do
    if out=$(Hyprland --verify-config --config "$f" 2>&1); then ok "hyprland $f"; else falla "hyprland $f: $out"; fi
done

# 4. Waybar: JSON válido (sin comentarios)
for f in pkgs/*/root/**/waybar/config.jsonc; do
    if jq empty "$f" 2>/dev/null; then ok "waybar $f"; else falla "waybar $f: JSON inválido"; fi
done

# 5. QML (tema SDDM): sintaxis con qmllint si está disponible
if command -v /usr/lib/qt6/bin/qmllint >/dev/null; then
    for f in pkgs/*/root/**/*.qml; do
        if out=$(/usr/lib/qt6/bin/qmllint "$f" 2>&1); then ok "qml $f"; else falla "qml $f: $out"; fi
    done
fi

if ((fallos)); then
    echo "$fallos comprobación(es) fallaron." >&2
    exit 1
fi
echo "Configuración válida."
