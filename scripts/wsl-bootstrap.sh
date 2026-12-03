#!/usr/bin/env bash
# RanitaxOS: prepara Arch Linux en WSL2 para construir paquetes y la ISO.
# Uso (desde Windows):  wsl -d archlinux -u root -- bash scripts/wsl-bootstrap.sh
# Es idempotente: se puede ejecutar varias veces.
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "Ejecuta este script como root (wsl -d archlinux -u root -- bash $0)." >&2
    exit 1
fi

msg() { printf '\e[1;32m==>\e[0m %s\n' "$*"; }

CACHYOS_KEY=F3B607488DB35A47
# shellcheck disable=SC2016  # $arch y $repo los expande pacman, no bash
CACHYOS_MIRROR='https://mirror.cachyos.org/repo/$arch/$repo'
CONF=/etc/pacman.conf

TOOLS=(
    archiso devtools base-devel bats shellcheck jq
    hyprland waybar rofi xorg-server-xvfb qt6-declarative
    python-pillow python-numpy librsvg imagemagick github-cli
    os-prober mesa-utils vulkan-tools ntfs-3g dosfstools
    git sudo pacman-contrib namcap
)
# Por si algún día sale de [extra] (hoy está allí, ver docs/hechos-verificados.md):
# en ese caso lo compilará Task 2b desde pkgs/aur/.
OPTIONAL=(python-vdf)

msg "Llavero de pacman"
if [[ ! -s /etc/pacman.d/gnupg/trustdb.gpg ]]; then
    pacman-key --init
    pacman-key --populate archlinux
fi

msg "Habilitando [multilib]"
if ! grep -q '^\[multilib\]' "$CONF"; then
    sed -i '/^#\[multilib\]$/{N;s/^#\[multilib\]\n#Include/[multilib]\nInclude/}' "$CONF"
    grep -q '^\[multilib\]' "$CONF" || printf '\n[multilib]\nInclude = /etc/pacman.d/mirrorlist\n' >> "$CONF"
fi

msg "Añadiendo [cachyos] (genérico x86-64, por debajo de los repositorios de Arch)"
if ! pacman-key --list-keys "$CACHYOS_KEY" &>/dev/null; then
    pacman-key --recv-keys "$CACHYOS_KEY" --keyserver keyserver.ubuntu.com
    pacman-key --lsign-key "$CACHYOS_KEY"
fi
if [[ ! -f /etc/pacman.d/cachyos-mirrorlist ]]; then
    printf 'Server = %s\n' "$CACHYOS_MIRROR" > /etc/pacman.d/cachyos-mirrorlist
fi
if ! grep -q '^\[cachyos\]' "$CONF"; then
    # Al final del archivo: pacman da prioridad al primer repositorio que tenga el paquete.
    printf '\n[cachyos]\nInclude = /etc/pacman.d/cachyos-mirrorlist\n' >> "$CONF"
fi

msg "Actualizando el sistema"
pacman -Syu --noconfirm
pacman -S --noconfirm --needed --overwrite /etc/pacman.d/cachyos-mirrorlist \
    cachyos-keyring cachyos-mirrorlist
# pacman deja la lista completa del paquete como .pacnew: usarla en lugar del espejo único inicial.
if [[ -f /etc/pacman.d/cachyos-mirrorlist.pacnew ]]; then
    mv /etc/pacman.d/cachyos-mirrorlist.pacnew /etc/pacman.d/cachyos-mirrorlist
fi

msg "Instalando herramientas de construcción"
pacman -S --noconfirm --needed "${TOOLS[@]}"
for p in "${OPTIONAL[@]}"; do
    if pacman -Si "$p" &>/dev/null; then
        pacman -S --noconfirm --needed "$p"
    else
        echo "AVISO: $p no está en los repositorios; se construirá desde pkgs/aur/ (Task 2b)."
    fi
done

msg "Usuario builder"
if ! id builder &>/dev/null; then
    useradd -m -G wheel -s /bin/bash builder
fi
# Solo en el entorno de construcción (WSL), nunca en el sistema instalado.
printf 'builder ALL=(ALL:ALL) NOPASSWD: ALL\n' > /etc/sudoers.d/10-builder
chmod 0440 /etc/sudoers.d/10-builder
visudo -cf /etc/sudoers.d/10-builder >/dev/null
# El repositorio está en /mnt/c (dueño: el usuario de Windows); sin esto git se niega a leerlo.
if ! sudo -u builder git config --global --get-all safe.directory | grep -qx '\*'; then
    sudo -u builder git config --global --add safe.directory '*'
fi

msg "Listo: entorno de construcción de RanitaxOS preparado."
