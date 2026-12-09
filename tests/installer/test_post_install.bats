#!/usr/bin/env bats
# Task 10: post-install de ranitax-installer (se ejecuta en el chroot del sistema instalado).
# Ejecutar dentro de WSL como builder, desde la raíz del repo:  bats tests/installer/
#
# TARGET apunta a una copia falsa del sistema instalado (el airootfs del perfil + sus enlaces); los comandos
# que tocan el sistema de verdad son stubs que registran sus llamadas en $CALLS.

setup() {
    REPO_ROOT=$(cd "$BATS_TEST_DIRNAME/../.." && pwd)
    POST="$REPO_ROOT/pkgs/ranitax-installer/root/usr/lib/ranitax/installer/post-install"
    export TARGET="$BATS_TEST_TMPDIR/root"
    export CALLS="$BATS_TEST_TMPDIR/calls"
    : > "$CALLS"
    unset STUB_FAIL STUB_VIRT STUB_NO_INSTALADOS STUB_FAIL_RNS_NVIDIA
    # Copia en ext4: en /mnt/c no se puede hacer chmod.
    cp -r "$BATS_TEST_DIRNAME/stubs" "$BATS_TEST_TMPDIR/stubs"
    chmod +x "$BATS_TEST_TMPDIR"/stubs/*
    export PATH="$BATS_TEST_TMPDIR/stubs:$PATH"

    # Sistema instalado falso = lo que unpackfs copia del live.
    mkdir -p "$TARGET"
    cp -r "$REPO_ROOT/profile/airootfs/." "$TARGET/"
    local path arrow dest
    while read -r path arrow dest; do
        [[ -z $path || $path == \#* ]] && continue
        mkdir -p "$(dirname "$TARGET/$path")"
        ln -sfn "$dest" "$TARGET/$path"
    done < "$REPO_ROOT/profile/symlinks.txt"
    # mkarchiso borra /boot del squashfs; los kernels quedan en /usr/lib/modules.
    for k in 6.18.1-1-cachyos:linux-cachyos 6.12.60-1-cachyos-lts:linux-cachyos-lts; do
        mkdir -p "$TARGET/usr/lib/modules/${k%%:*}"
        echo "kernel ${k#*:}" > "$TARGET/usr/lib/modules/${k%%:*}/vmlinuz"
        echo "${k#*:}" > "$TARGET/usr/lib/modules/${k%%:*}/pkgbase"
    done
    mkdir -p "$TARGET/usr/lib/modules/6.18.1-1-cachyos-extramodules"   # sin pkgbase: no es un kernel
    mkdir -p "$TARGET/boot" "$TARGET/swap" "$TARGET/.snapshots" "$TARGET/etc/default"
    printf 'GRUB_DEFAULT=0\n#GRUB_DISABLE_OS_PROBER=false\n' > "$TARGET/etc/default/grub"
    printf 'UUID=abcd / btrfs subvol=/@,compress=zstd:1,noatime 0 0\n' > "$TARGET/etc/fstab"
}

called() { grep -qF -- "$1" "$CALLS"; }
# Número de la primera línea de $CALLS que contiene el texto (falla si no está).
line_of() { local n; n=$(grep -nF -- "$1" "$CALLS" | head -1 | cut -d: -f1); [[ -n $n ]] || { echo "no se llamó: $1" >&2; return 1; }; echo "$n"; }
# Igual, pero la línea completa tiene que ser exactamente el texto.
line_x() { local n; n=$(grep -nxF -- "$1" "$CALLS" | head -1 | cut -d: -f1); [[ -n $n ]] || { echo "no se llamó: $1" >&2; return 1; }; echo "$n"; }

@test "post-install existe, es ejecutable y usa set -euo pipefail" {
    [ -x "$POST" ] || [ -f "$POST" ]
    grep -qx 'set -euo pipefail' "$POST"
    run bash -n "$POST"
    [ "$status" -eq 0 ]
}

@test "los pasos van en el orden del plan" {
    run bash "$POST"
    echo "$output"; cat "$CALLS"
    [ "$status" -eq 0 ]
    local prev=0 n step
    for step in "passwd -l root" "userdel -rf liveuser" "btrfs filesystem mkswapfile" "create-config" \
                "mkinitcpio -P" "grub-mkconfig" "pacman-key --init" "pacman-key --populate" \
                "systemctl preset-all" "pacman -Rnsu --noconfirm" \
                "pacman -Rns --noconfirm calamares ranitax-installer cage"; do
        n=$(line_of "$step")
        (( n > prev )) || { echo "fuera de orden: $step (línea $n, anterior $prev)"; return 1; }
        prev=$n
    done
}

@test "en UEFI crea llaves de sbctl y firma GRUB y los kernels, sin enrolar" {
    mkdir -p "$TARGET/sys/firmware/efi" "$TARGET/boot/efi/EFI/RanitaxOS"
    : > "$TARGET/boot/efi/EFI/RanitaxOS/grubx64.efi"
    run bash "$POST"
    echo "$output"; cat "$CALLS"
    [ "$status" -eq 0 ]
    [ "$(line_x "sbctl create-keys")" -gt "$(line_of "grub-mkconfig")" ]
    called "sbctl sign -s $TARGET/boot/efi/EFI/RanitaxOS/grubx64.efi"
    called "sbctl sign -s $TARGET/boot/vmlinuz-linux-cachyos"
    called "sbctl sign -s $TARGET/boot/vmlinuz-linux-cachyos-lts"
    ! called "sbctl enroll-keys" || false
    ! called "sbctl sign -s $TARGET/boot/efi/EFI/BOOT/BOOTX64.EFI" || false
}

@test "en UEFI firma también el respaldo EFI/BOOT/BOOTX64.EFI solo si es de ranitax-grub-install" {
    mkdir -p "$TARGET/sys/firmware/efi" "$TARGET/boot/efi/EFI/RanitaxOS" "$TARGET/boot/efi/EFI/BOOT"
    : > "$TARGET/boot/efi/EFI/RanitaxOS/grubx64.efi"
    : > "$TARGET/boot/efi/EFI/BOOT/BOOTX64.EFI"
    : > "$TARGET/boot/efi/EFI/BOOT/ranitax-respaldo"
    run bash "$POST"
    echo "$output"; cat "$CALLS"
    [ "$status" -eq 0 ]
    called "sbctl sign -s $TARGET/boot/efi/EFI/BOOT/BOOTX64.EFI"
}

@test "si sbctl falla la instalación sigue; en BIOS no se firma nada" {
    mkdir -p "$TARGET/sys/firmware/efi"
    STUB_FAIL=sbctl run bash "$POST"
    [ "$status" -eq 0 ]
    [[ $output == *"ribbit secureboot activar"* ]]
    rm -rf "$TARGET/sys/firmware/efi"; : > "$CALLS"
    run bash "$POST"
    [ "$status" -eq 0 ]
    ! called "sbctl" || false
}

@test "bloquea root" {
    run bash "$POST"
    called "passwd -l root"
}

@test "passwd cambia también la contraseña del llavero de GNOME (una sola vez) y el llavero del live no queda" {
    mkdir -p "$TARGET/etc/pam.d"
    printf '#%%PAM-1.0\nauth\t\tinclude\t\tsystem-auth\npassword\tinclude\t\tsystem-auth\n' > "$TARGET/etc/pam.d/passwd"
    run bash "$POST"
    [ "$status" -eq 0 ]
    [ "$(grep -c 'pam_gnome_keyring' "$TARGET/etc/pam.d/passwd")" -eq 1 ]
    grep -qx -- '-password optional pam_gnome_keyring.so' "$TARGET/etc/pam.d/passwd"
    run bash "$POST"
    [ "$(grep -c 'pam_gnome_keyring' "$TARGET/etc/pam.d/passwd")" -eq 1 ]
    [ ! -e "$TARGET/usr/local/share/ranitax-live" ]
}

@test "borra la configuración del live (sudoers, polkit, autologin, instalador)" {
    run bash "$POST"
    [ "$status" -eq 0 ]
    for f in etc/sudoers.d/10-liveuser etc/polkit-1/rules.d/49-liveuser.rules \
             etc/sddm.conf.d/00-live-autologin.conf etc/xdg/autostart/ranitax-welcome.desktop; do
        [ ! -e "$TARGET/$f" ] || { echo "sigue: $f"; return 1; }
    done
}

@test "no queda ningún archivo del live salvo los que el sistema instalado necesita" {
    run bash "$POST"
    [ "$status" -eq 0 ]
    # Se conservan: identidad y usuarios (Calamares y userdel los ajustan), pacman.conf con [ranitax] en /opt,
    # los hooks de pacman del perfil (mkarchiso ya los borra al construir) y la config de gpg de root.
    local keep='^(etc/hostname|etc/pacman.conf|etc/passwd|etc/shadow|etc/pacman.d/hooks/.*|root/.gnupg/scdaemon.conf)$'
    local left
    left=$(cd "$REPO_ROOT/profile/airootfs" && find . -type f | sed 's|^\./||' | grep -Ev "$keep" |
           while read -r f; do if [[ -e $TARGET/$f ]]; then echo "$f"; fi; done)
    [ -z "$left" ] || { echo "siguen en el sistema instalado:"; echo "$left"; return 1; }
}

@test "quita las unidades exclusivas del live y sus enlaces, incluido el bloqueo de gpt-auto" {
    run bash "$POST"
    [ "$status" -eq 0 ]
    run find "$TARGET/etc/systemd" \( -name 'choose-mirror.service' -o -name 'pacman-init.service' \
        -o -name 'livecd-alsa-unmuter.service' -o -name 'etc-pacman.d-gnupg.mount' \
        -o -name 'systemd-gpt-auto-generator' \)
    [ -z "$output" ] || { echo "$output"; return 1; }
    # Lo que no es del live sigue (lo ajusta preset-all).
    [ -L "$TARGET/etc/systemd/system/display-manager.service" ]
}

@test "crea el swapfile de 4 GiB con btrfs y lo añade a fstab con pri=10 una sola vez" {
    run bash "$POST"
    [ "$status" -eq 0 ]
    called "btrfs filesystem mkswapfile --size 4g $TARGET/swap/swapfile"
    grep -qx '/swap/swapfile none swap defaults,pri=10 0 0' "$TARGET/etc/fstab"
    grep -q 'subvol=/@,' "$TARGET/etc/fstab"
    run bash "$POST"
    [ "$(grep -c '/swap/swapfile' "$TARGET/etc/fstab")" -eq 1 ]
}

@test "snapper crea la config root con la plantilla ranitax sobre el subvolumen @snapshots" {
    run bash "$POST"
    [ "$status" -eq 0 ]
    called "snapper --no-dbus -c root create-config -t ranitax $TARGET/"
    # create-config crea su propio .snapshots: se borra y se vuelve a montar @snapshots (fstab).
    (( $(line_x "umount $TARGET/.snapshots") < $(line_of "create-config") ))
    (( $(line_of "create-config") < $(line_of "btrfs subvolume delete $TARGET/.snapshots") ))
    (( $(line_of "btrfs subvolume delete") < $(line_x "mount $TARGET/.snapshots") ))
    [ -d "$TARGET/.snapshots" ]
}

@test "repone los kernels en /boot desde /usr/lib/modules antes de mkinitcpio" {
    run bash "$POST"
    [ "$status" -eq 0 ]
    [ "$(cat "$TARGET/boot/vmlinuz-linux-cachyos")" = "kernel linux-cachyos" ]
    [ "$(cat "$TARGET/boot/vmlinuz-linux-cachyos-lts")" = "kernel linux-cachyos-lts" ]
    [ "$(find "$TARGET/boot" -name 'vmlinuz-*' | wc -l)" -eq 2 ]
}

@test "mkinitcpio corre sin el drop-in de archiso y grub-mkconfig con os-prober activado" {
    run bash "$POST"
    [ "$status" -eq 0 ]
    [ ! -e "$TARGET/etc/mkinitcpio.conf.d/zz-archiso.conf" ]
    grep -qx 'GRUB_DISABLE_OS_PROBER=false' "$TARGET/etc/default/grub"
    [ "$(grep -c 'GRUB_DISABLE_OS_PROBER' "$TARGET/etc/default/grub")" -eq 1 ]
    called "grub-mkconfig -o $TARGET/boot/grub/grub.cfg"
}

@test "las llaves de pacman: archlinux, cachyos y ranitax" {
    run bash "$POST"
    called "pacman-key --populate archlinux cachyos ranitax"
}

@test "preset-all recibe SYSTEMD_OFFLINE=1" {
    run bash "$POST"
    called "systemctl preset-all [SYSTEMD_OFFLINE=1]"
}

@test "sin máquina virtual (none) quita las herramientas del live y todas las de VM" {
    export STUB_VIRT=none
    run bash "$POST"
    [ "$status" -eq 0 ]
    local l p
    l=$(grep -F -- "pacman -Rnsu --noconfirm" "$CALLS")
    for p in nmap sequoia-sq mkinitcpio-archiso syslinux virtualbox-guest-utils open-vm-tools qemu-guest-agent hyperv; do
        [[ " $l " == *" $p "* ]] || { echo "falta $p: $l"; return 1; }
    done
}

@test "en VirtualBox (oracle) conserva virtualbox-guest-utils y quita las demás de VM" {
    export STUB_VIRT=oracle
    run bash "$POST"
    [ "$status" -eq 0 ]
    local l
    l=$(grep -F -- "pacman -Rnsu --noconfirm" "$CALLS")
    [[ $l != *virtualbox-guest-utils* && $l == *open-vm-tools* ]]
    called "pacman -Rns --noconfirm calamares ranitax-installer cage"
}

@test "solo pide quitar los paquetes instalados" {
    export STUB_VIRT=none STUB_NO_INSTALADOS="nmap hyperv"
    run bash "$POST"
    [ "$status" -eq 0 ]
    local l
    l=$(grep -F -- "pacman -Rnsu --noconfirm" "$CALLS")
    [[ " $l " != *" nmap "* && " $l " != *" hyperv "* && $l == *tcpdump* ]]
}

@test "conserva lo que usa el escritorio (NetworkManager, ppp, dnsmasq, pcsclite, vim)" {
    run bash "$POST"
    local l p
    l=$(grep -F -- "pacman -Rnsu --noconfirm" "$CALLS")
    for p in networkmanager ppp dnsmasq pcsclite vim; do
        [[ " $l " != *" $p "* ]] || { echo "no debe quitar $p"; return 1; }
    done
}

@test "si un paso falla, post-install sale distinto de 0 y no sigue" {
    export STUB_FAIL=mkinitcpio
    run bash "$POST"
    [ "$status" -ne 0 ]
    ! called "grub-mkconfig" || false
    ! called "calamares" || false
}

@test "si userdel falla (liveuser ya no existe) sigue igual" {
    export STUB_FAIL=userdel
    run bash "$POST"
    [ "$status" -eq 0 ]
    called "pacman -Rns --noconfirm calamares ranitax-installer cage"
}

@test "GRUB usa el tema rana si está instalado (y nada si no está)" {
    run bash "$POST"
    [ "$status" -eq 0 ]
    ! grep -q '^GRUB_THEME=' "$TARGET/etc/default/grub" || false
    mkdir -p "$TARGET/usr/share/grub/themes/ranitax"
    touch "$TARGET/usr/share/grub/themes/ranitax/theme.txt"
    run bash "$POST"
    grep -qx 'GRUB_THEME="/usr/share/grub/themes/ranitax/theme.txt"' "$TARGET/etc/default/grub"
    [ "$(grep -c '^GRUB_THEME=' "$TARGET/etc/default/grub")" -eq 1 ]
}

@test "arranque gráfico: tema ranitax antes del initramfs y splash en la línea del kernel, una sola vez" {
    mkdir -p "$TARGET/usr/share/plymouth/themes/ranitax"
    touch "$TARGET/usr/share/plymouth/themes/ranitax/ranitax.plymouth"
    printf 'GRUB_CMDLINE_LINUX_DEFAULT="loglevel=3 quiet"\n' >> "$TARGET/etc/default/grub"
    run bash "$POST"
    [ "$status" -eq 0 ]
    [ "$(grep -n -m1 '^plymouth-set-default-theme ranitax$' "$CALLS" | cut -d: -f1)" -lt \
      "$(grep -n -m1 '^mkinitcpio -P' "$CALLS" | cut -d: -f1)" ]
    grep -qx 'GRUB_CMDLINE_LINUX_DEFAULT="splash loglevel=3 quiet"' "$TARGET/etc/default/grub"
}

@test "si la línea del kernel ya tiene splash no se repite" {
    printf 'GRUB_CMDLINE_LINUX_DEFAULT="quiet splash"
' >> "$TARGET/etc/default/grub"
    run bash "$POST"
    [ "$status" -eq 0 ]
    [ "$(grep -o splash "$TARGET/etc/default/grub" | wc -l)" -eq 1 ]
}

@test "sin el tema de la rana no se cambia el de Plymouth" {
    run bash "$POST"
    [ "$status" -eq 0 ]
    ! called "plymouth-set-default-theme" || false
}

@test "el sistema instalado busca las actualizaciones de RanitaxOS en internet, no en la copia de la ISO" {
    mkdir -p "$TARGET/opt/ranitax/repo"
    touch "$TARGET/opt/ranitax/repo/ranitax.db"
    run bash "$POST"
    [ "$status" -eq 0 ]
    grep -A3 '^\[ranitax\]$' "$TARGET/etc/pacman.conf" | grep -qx 'Server = https://github.com/riiisitass/RanitaxOS/releases/download/repo'
    grep -A3 '^\[ranitax\]$' "$TARGET/etc/pacman.conf" | grep -qx 'SigLevel = Required'
    ! grep -q 'file:///opt/ranitax/repo$' "$TARGET/etc/pacman.conf"
    [ ! -e "$TARGET/opt/ranitax/repo" ]
}

# Gráfica falsa en $TARGET/sys: <dirección> <device>
gpu_nvidia() {
    local d="$TARGET/sys/bus/pci/devices/$1"
    mkdir -p "$d"
    echo 0x10de > "$d/vendor"; echo 0x030000 > "$d/class"; echo "$2" > "$d/device"
}

@test "NVIDIA anterior a Turing (GTX 1060): quita nvidia-open y nvidia-utils antes del initramfs" {
    gpu_nvidia 0000:01:00.0 0x1c03
    mkdir -p "$TARGET/sys/bus/pci/devices/0000:01:00.1"
    echo 0x10de > "$TARGET/sys/bus/pci/devices/0000:01:00.1/vendor"; echo 0x040300 > "$TARGET/sys/bus/pci/devices/0000:01:00.1/class"
    run bash "$POST"
    [ "$status" -eq 0 ]
    local l
    l=$(grep -F -- "pacman -Rns --noconfirm linux-cachyos-nvidia-open" "$CALLS")
    [[ $l == *" linux-cachyos-lts-nvidia-open "* && $l == *" nvidia-utils "* && $l == *" lib32-nvidia-utils"* ]]
    (( $(line_of "pacman -Rns --noconfirm linux-cachyos-nvidia-open") < $(line_of "mkinitcpio -P") ))
    [ ! -e "$TARGET/etc/systemd/system/multi-user.target.wants/nvidia-powerd.service" ]
}

@test "NVIDIA Turing o más nueva (GTX 1650, RTX 3050), o sin NVIDIA: conserva el driver" {
    gpu_nvidia 0000:01:00.0 0x1f82
    run bash "$POST"
    [ "$status" -eq 0 ]
    ! called "nvidia-open" || false
    rm -rf "$TARGET/sys"; : > "$CALLS"
    run bash "$POST"
    ! called "nvidia-open" || false
}

@test "con una NVIDIA vieja y otra nueva conserva el driver" {
    gpu_nvidia 0000:01:00.0 0x1b80
    gpu_nvidia 0000:02:00.0 0x2584
    run bash "$POST"
    [ "$status" -eq 0 ]
    ! called "nvidia-open" || false
}

@test "si no se puede quitar el driver de una NVIDIA vieja, desbloquea nouveau y sigue" {
    gpu_nvidia 0000:01:00.0 0x1380
    export STUB_FAIL_RNS_NVIDIA=1
    run bash "$POST"
    [ "$status" -eq 0 ]
    [ -f "$TARGET/etc/modprobe.d/nvidia-utils.conf" ] && [ ! -s "$TARGET/etc/modprobe.d/nvidia-utils.conf" ]
    called "pacman -Rns --noconfirm calamares ranitax-installer cage"
}
