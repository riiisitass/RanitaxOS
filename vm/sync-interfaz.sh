#!/usr/bin/env bash
# RanitaxOS: copia la interfaz del repo (pkgs/ranitax-interfaz/files/ranitax) a la VM RanitaxOS-test y reinicia la
# barra (qs), para ver un cambio de QML en la sesión en vivo sin rearmar la ISO ni publicar el repo.
# Uso (Git Bash o WSL, desde cualquier carpeta):  bash vm/sync-interfaz.sh
# Necesita una ISO -test arrancada (ranitax-testkit: SSH con la llave vm/ranitax-test en el puerto 2222).
# Variables: VM_USER (por defecto liveuser), VM_PORT (por defecto 2222).
# Solo escribe los archivos que cambiaron (el espacio del live es limitado) y borra los que ya no están en el repo.
# Lo copiado se pierde al reiniciar el live; en un sistema instalado lo pisa el siguiente ribbit update.
set -euo pipefail
cd "$(dirname "$0")/.."

user=${VM_USER:-liveuser}
port=${VM_PORT:-2222}
src=pkgs/ranitax-interfaz/files/ranitax
opts=(-i vm/ranitax-test -p "$port" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null
      -o LogLevel=ERROR -o ConnectTimeout=10)

[[ -f vm/ranitax-test ]] || { echo "Falta la llave vm/ranitax-test" >&2; exit 1; }
[[ -d $src ]] || { echo "Falta $src" >&2; exit 1; }

# ranitax-tema (reglas de Hyprland: hyprbars, ventanas…): si cambió, se copia y se vuelve a aplicar
if ! ssh "${opts[@]}" "$user@127.0.0.1" 'cat /usr/bin/ranitax-tema' 2>/dev/null | cmp -s - pkgs/ranitax-interfaz/tema/ranitax-tema; then
    ssh "${opts[@]}" "$user@127.0.0.1" 'sudo install -m755 /dev/stdin /usr/bin/ranitax-tema && export XDG_RUNTIME_DIR=/run/user/$(id -u) HYPRLAND_INSTANCE_SIGNATURE=$(ls /run/user/$(id -u)/hypr | head -1) && ranitax-tema apply >/dev/null && echo "  copiado: ranitax-tema (y aplicado)"'         < pkgs/ranitax-interfaz/tema/ranitax-tema
fi

# El repo se desempaqueta en /tmp (tmpfs, aparte del espacio del live) y se compara archivo por archivo.
tar -C "$src" -cf - . | ssh "${opts[@]}" "$user@127.0.0.1" '
    set -e
    dst=/etc/xdg/quickshell/ranitax
    tmp=$(mktemp -d)
    trap "rm -rf \"$tmp\"" EXIT
    tar -C "$tmp" -xf - --warning=no-timestamp
    n=0
    while IFS= read -r -d "" f; do
        f=${f#./}
        if ! cmp -s "$tmp/$f" "$dst/$f"; then
            sudo install -Dm644 "$tmp/$f" "$dst/$f"
            echo "  copiado: $f"
            n=$((n + 1))
        fi
    done < <(cd "$tmp" && find . -type f -print0)
    while IFS= read -r -d "" f; do
        f=${f#./}
        if [[ ! -e $tmp/$f ]]; then
            sudo rm -f "$dst/$f"
            echo "  borrado: $f"
            n=$((n + 1))
        fi
    done < <(cd "$dst" && find . -type f -print0)
    if ((n == 0)); then
        echo "Nada que copiar: la VM ya tiene esta interfaz."
        exit 0
    fi

    # Quickshell no recarga solo: se cierra y Hyprland lo vuelve a lanzar con su entorno.
    export XDG_RUNTIME_DIR=/run/user/$(id -u)
    export HYPRLAND_INSTANCE_SIGNATURE=$(ls "$XDG_RUNTIME_DIR/hypr" | head -1)
    export WAYLAND_DISPLAY=wayland-1 LANG=C.UTF-8
    qs -c ranitax kill >/dev/null 2>&1 || true
    sleep 1
    hyprctl dispatch "hl.dsp.exec_cmd(\"qs -c ranitax\")" >/dev/null
    sleep 4
    if pgrep -x qs >/dev/null; then
        echo "Listo: $n archivo(s) y barra reiniciada (la pantalla parpadea en negro un momento: es normal)."
        qs -c ranitax log 2>/dev/null | grep -E " ERROR|is not a type|Cannot assign" | tail -5 || true
    else
        echo "La barra no arrancó: revisa con «qs -c ranitax» en la VM." >&2
        exit 1
    fi
'
