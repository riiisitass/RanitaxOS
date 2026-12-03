#!/usr/bin/env bash
# RanitaxOS: valida la configuración que instalan los paquetes ranitax-*.
# Uso (dentro de WSL, desde la raíz del repo): bash tests/config/validate.sh
# Cada comprobación se salta si todavía no existen sus archivos. Sale con 0 solo si todo pasa.
set -uo pipefail
cd "$(dirname "$0")/../.." || exit 1
# dotglob: los dotfiles viven en etc/skel/.config, que ** no recorre sin él.
shopt -s nullglob globstar dotglob

fallos=0
ok()    { printf 'OK    %s\n' "$*"; }
falla() { printf 'FALLA %s\n' "$*"; fallos=$((fallos + 1)); }

# 1. Reglas udev
for f in pkgs/*/root/**/rules.d/*.rules; do
    if out=$(udevadm verify "$f" 2>&1); then ok "udev $f"; else falla "udev $f: $out"; fi
done

# 2. Paleta (Global Constraints) en los archivos de tema: tests/config/palette-check.py --css
for f in pkgs/ranitax-{desktop,branding,sddm-theme,installer}/root/**/*.{css,rasi,conf,jsonc,qml,toml,ini,kvconfig,svg,lua,desc}; do
    extra=()
    # Excepción de terminal (revisor, Task 7): solo Kitty y el prompt de Starship.
    [[ $f == */kitty/kitty.conf || $f == */starship.toml ]] && extra=(--terminal)
    if out=$(python3 tests/config/palette-check.py --css "${extra[@]}" "$f" 2>&1); then ok "paleta $f"; else falla "paleta $f: $(grep FUERA <<<"$out" | tr -s ' ' | tr '\n' ' ')"; fi
done

# 3. Hyprland (flag verificado en docs/hechos-verificados.md). Se valida la copia de /etc/skel en un HOME
#    temporal (como la vería el usuario). Hyprland >= 0.55 usa hyprland.lua.
for skel in pkgs/*/root/etc/skel; do
    [[ -f $skel/.config/hypr/hyprland.lua ]] || continue
    h=$(mktemp -d); cp -r "$skel/." "$h/"
    if out=$(HOME=$h XDG_CONFIG_HOME=$h/.config Hyprland --verify-config --config "$h/.config/hypr/hyprland.lua" 2>&1) &&
       ! grep -qiE 'error|invalid' <<<"${out//config ok/}"; then
        ok "hyprland $skel"
    else
        falla "hyprland $skel: $out"
    fi
    rm -rf "$h"
done

# 4. Waybar: JSON válido (sin comentarios)
for f in pkgs/*/root/**/waybar/config.jsonc; do
    if jq empty "$f" 2>/dev/null; then ok "waybar $f"; else falla "waybar $f: JSON inválido"; fi
done

# 4b. Rofi: carga el .rasi (y su tema) en una pantalla virtual.
for f in pkgs/*/root/**/rofi/config.rasi; do
    if out=$(xvfb-run -a rofi -config "$f" -dump-theme 2>&1 >/dev/null) && [[ -z $out ]]; then ok "rofi $f"; else falla "rofi $f: $out"; fi
done

# 4c. JSON de swaync, fastfetch y Heroic
for f in pkgs/*/root/**/{swaync/config.json,fastfetch/config.jsonc,heroic/config.json}; do
    if jq empty "$f" 2>/dev/null; then ok "json $f"; else falla "json $f: JSON inválido"; fi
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
