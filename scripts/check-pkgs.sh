#!/usr/bin/env bash
# RanitaxOS: comprueba que existen con su nombre exacto los paquetes que usa la distro (§10 del diseño).
# Uso: bash scripts/check-pkgs.sh [--build]
#   Imprime "OK <pkg> <repo|aur> <versión>" o "FALTA <pkg>". Sale con 0 solo si no falta ninguno.
#   --build: además ejecuta `makepkg --printsrcinfo` sobre cada pkgs/aur/*/PKGBUILD.
set -uo pipefail

cd "$(dirname "$0")/.." || exit 1

AUR_RPC='https://aur.archlinux.org/rpc/v5/info'

# §10 del diseño y paquetes nombrados en §3 (lo que se fija en PKGBUILD y en el perfil).
PKGS=(
    # Kernels y NVIDIA (§3.3, §3.5)
    linux-cachyos linux-cachyos-headers linux-cachyos-nvidia-open
    linux-cachyos-lts linux-cachyos-lts-headers linux-cachyos-lts-nvidia-open
    nvidia-utils lib32-nvidia-utils nvidia-prime
    # Respaldo de §10
    linux-lts nvidia-open-lts
    # Firmware
    linux-firmware linux-firmware-mediatek amd-ucode sof-firmware fwupd
    # Rendimiento CachyOS
    cachyos-settings scx-scheds scx-tools cachyos-ananicy-rules ananicy-cpp
    # Instantáneas
    snapper snap-pac grub grub-btrfs btrfs-progs efibootmgr os-prober
    # Escritorio
    hyprland hyprlock hypridle hyprpaper hyprpolkitagent waybar rofi swaync kitty starship fastfetch
    thunar librewolf qt6ct kvantum papirus-icon-theme papirus-folders whitesur-icon-theme bibata-cursor-theme-bin tokyonight-gtk-theme-git
    inter-font ttf-jetbrains-mono-nerd sddm quickshell
    gnome-keyring libsecret xdg-desktop-portal-hyprland xdg-desktop-portal-gtk xdg-user-dirs
    networkmanager pipewire wireplumber flatpak zram-generator
    # Gaming (§3.6)
    steam steam-devices proton-cachyos-slr lutris wine-staging winetricks
    gamemode lib32-gamemode mangohud lib32-mangohud gamescope
    vulkan-radeon lib32-vulkan-radeon python-vdf
    # Desde AUR, vendorizados (§3.2)
    asusctl supergfxctl rog-control-center heroic-games-launcher-bin proton-ge-custom-bin calamares paru
)

# Todo lo de profile/packages.x86_64 que no sea ranitax-* (cuando exista el perfil).
if [[ -f profile/packages.x86_64 ]]; then
    while read -r p; do
        [[ -z $p || $p == \#* || $p == ranitax-* || $p == ribbit ]] && continue
        PKGS+=("$p")
    done < profile/packages.x86_64
fi

mapfile -t PKGS < <(printf '%s\n' "${PKGS[@]}" | awk '!seen[$0]++')

faltan=0
for p in "${PKGS[@]}"; do
    if info=$(LC_ALL=C pacman -Si "$p" 2>/dev/null); then
        repo=$(awk -F': ' '/^Repository/{print $2; exit}' <<<"$info")
        ver=$(awk -F': ' '/^Version/{print $2; exit}' <<<"$info")
        echo "OK $p $repo $ver"
        continue
    fi
    # AUR: un paquete por petición.
    ver=$(curl -fsS --get "$AUR_RPC" --data-urlencode "arg[]=$p" \
          | jq -r '.results[0].Version // empty' 2>/dev/null)
    if [[ -n $ver ]]; then
        echo "OK $p aur $ver"
    else
        echo "FALTA $p"
        faltan=$((faltan + 1))
    fi
done

if [[ ${1:-} == --build ]]; then
    shopt -s nullglob
    for pb in pkgs/aur/*/PKGBUILD; do
        d=$(dirname "$pb")
        if (cd "$d" && makepkg --printsrcinfo >/dev/null); then
            echo "OK srcinfo $d"
        else
            echo "FALTA srcinfo $d"
            faltan=$((faltan + 1))
        fi
    done
fi

if ((faltan)); then
    echo "Faltan $faltan paquete(s)." >&2
    exit 1
fi
echo "Todos los paquetes existen."
