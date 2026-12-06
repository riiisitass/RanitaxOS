#!/usr/bin/env bats
# Task 3: ranitax-settings (sistema base).
# Ejecutar dentro de WSL como builder, desde la raíz del repo:  bats tests/settings/
# Los tests del paquete construido necesitan antes scripts/build-repo.sh.

setup() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    R=pkgs/ranitax-settings/root
    PRESET=$R/usr/lib/systemd/system-preset/80-ranitax.preset
}

@test "la regla udev de GPU es válida" {
    run udevadm verify "$R/usr/lib/udev/rules.d/70-ranitax-gpu.rules"
    echo "$output"
    [ "$status" -eq 0 ]
}

@test "la regla udev crea ranitax-igpu (boot_vga=1) y ranitax-dgpu (NVIDIA sin boot_vga)" {
    f=$R/usr/lib/udev/rules.d/70-ranitax-gpu.rules
    grep -E 'ATTRS\{boot_vga\}=="1".*SYMLINK\+="dri/ranitax-igpu"' "$f"
    grep -E 'ATTRS\{vendor\}=="0x10de".*ATTRS\{boot_vga\}=="0".*SYMLINK\+="dri/ranitax-dgpu"' "$f"
}

@test "el preset activa grub-btrfsd y nvidia-powerd y desactiva cups" {
    grep -qx 'enable grub-btrfsd.service' "$PRESET"
    grep -qx 'enable nvidia-powerd.service' "$PRESET"
    grep -qx 'disable cups.service' "$PRESET"
}

@test "Bluetooth activo por defecto (la interfaz lee el adaptador por D-Bus; sin bluetoothd dice 'no hay adaptador')" {
    grep -qx 'enable bluetooth.service' "$PRESET"
    ! grep -q 'disable bluetooth.service' "$PRESET"
    # y también en la sesión de prueba del USB
    grep -qx 'etc/systemd/system/bluetooth.target.wants/bluetooth.service -> /usr/lib/systemd/system/bluetooth.service' \
        profile/symlinks.txt
    grep -qx 'etc/systemd/system/dbus-org.bluez.service -> /usr/lib/systemd/system/bluetooth.service' profile/symlinks.txt
}

@test "zram-generator.conf usa la mitad de la RAM con zstd" {
    f=$R/etc/systemd/zram-generator.conf
    grep -q '^\[zram0\]' "$f"
    grep -Eq '^zram-size *= *ram / 2$' "$f"
    grep -Eq '^compression-algorithm *= *zstd$' "$f"
    grep -Eq '^swap-priority *= *100$' "$f"
}

@test "el .install ejecuta ufw-defaults en post_install y no en post_upgrade" {
    f=pkgs/ranitax-settings/ranitax-settings.install
    run bash -c "source '$f'; declare -f post_install"
    [[ $output == *ufw-defaults* ]]
    run bash -c "source '$f'; declare -f post_upgrade"
    [[ $output != *ufw-defaults* ]]
}

@test "mkinitcpio: hooks busybox con grub-btrfs-overlayfs al final y sin systemd" {
    f=$R/etc/mkinitcpio.conf.d/ranitax.conf
    grep -Eq 'HOOKS=\(base udev .*filesystems fsck grub-btrfs-overlayfs\)' "$f"
    # arranque gráfico: plymouth justo después de kms (necesita el modo gráfico del kernel)
    grep -q 'modconf kms plymouth keyboard' "$f"
    ! grep -q systemd "$f" || false
}

@test "NVIDIA: RTD3 activado y memoria de GPU inicializada" {
    f=$R/etc/modprobe.d/ranitax-nvidia.conf
    grep -q 'NVreg_DynamicPowerManagement=0x02' "$f"
    grep -q 'NVreg_InitializeSystemMemoryAllocations=1' "$f"
}

@test "scx_loader arranca scx_lavd en modo Gaming" {
    f=$R/etc/scx_loader/config.toml
    grep -qx 'default_sched = "scx_lavd"' "$f"
    grep -qx 'default_mode = "Gaming"' "$f"
}

@test "teclado latinoamericano y región de Chile" {
    grep -qx 'KEYMAP=la-latin1' "$R/etc/vconsole.conf"
    grep -qx 'LANG=es_CL.UTF-8' "$R/etc/locale.conf"
    grep -q '"latam"' "$R/etc/X11/xorg.conf.d/00-keyboard.conf"
}

@test "ufw: perfiles de Steam Remote Play y LocalSend" {
    f=$R/etc/ufw/applications.d/ranitax
    grep -qx 'ports=27031:27036/udp|27036:27037/tcp' "$f"
    grep -qx 'ports=53317/tcp|53317/udp' "$f"
}

@test "la configuración pasa validate.sh" {
    run bash tests/config/validate.sh
    echo "$output"
    [ "$status" -eq 0 ]
}

@test "el paquete construido no instala nada bajo /home ni /etc/skel y sudoers es 0440" {
    pkg=$(ls /srv/ranitax-repo/ranitax-settings-*.pkg.tar.zst | sort -V | tail -1)
    [ -n "$pkg" ]
    run bsdtar -tf "$pkg"
    ! grep -Eq '^(home|etc/skel)/' <<<"$output" || false
    run bsdtar -tvf "$pkg" etc/sudoers.d/10-ranitax-pwfeedback
    [[ $output == -r--r-----* ]]
}

@test "plantilla de snapper: 10 instantáneas y sin timeline" {
    f=$R/usr/share/snapper/config-templates/ranitax
    grep -qx 'NUMBER_LIMIT="10"' "$f"
    grep -qx 'TIMELINE_CREATE="no"' "$f"
    grep -qx 'FSTYPE="btrfs"' "$f"
    # el grupo wheel lista las instantáneas sin root (página Salud del centro)
    grep -qx 'ALLOW_GROUPS="wheel"' "$f"
}

@test "hook de locale: activa es_CL.UTF-8 y en_US.UTF-8 una sola vez y no toca las demás" {
    export RANITAX_ROOT=$BATS_TEST_TMPDIR/r
    mkdir -p "$RANITAX_ROOT/etc"
    printf '#en_US.UTF-8 UTF-8
#es_CL.UTF-8 UTF-8
#de_DE.UTF-8 UTF-8
' > "$RANITAX_ROOT/etc/locale.gen"
    sh $R/usr/share/libalpm/scripts/ranitax-locale
    sh $R/usr/share/libalpm/scripts/ranitax-locale
    grep -qx 'es_CL.UTF-8 UTF-8' "$RANITAX_ROOT/etc/locale.gen"
    grep -qx 'en_US.UTF-8 UTF-8' "$RANITAX_ROOT/etc/locale.gen"
    grep -qx '#de_DE.UTF-8 UTF-8' "$RANITAX_ROOT/etc/locale.gen"
    [ "$(grep -c '^es_CL' "$RANITAX_ROOT/etc/locale.gen")" -eq 1 ]
    grep -qx 'Target = glibc' $R/usr/share/libalpm/hooks/ranitax-locale.hook
}


@test "el preset deja la red a NetworkManager y resolved (sin systemd-networkd ni homed)" {
    grep -qx 'enable NetworkManager.service' "$PRESET"
    grep -qx 'enable systemd-resolved.service' "$PRESET"
    local u
    for u in systemd-networkd.service systemd-networkd-wait-online.service systemd-homed.service; do
        grep -qx "disable $u" "$PRESET" || { echo "falta disable $u"; return 1; }
    done
}

@test "grub-btrfsd no corre en la sesión en vivo (no hay Btrfs y saldría en systemctl --failed)" {
    f=$R/usr/lib/systemd/system/grub-btrfsd.service.d/10-ranitax-vivo.conf
    grep -qx '\[Unit\]' "$f"
    grep -qx 'ConditionPathExists=!/run/archiso' "$f"
}

@test "systemd-loop@ no adjunta el DVD de la sesión en vivo (systemd 262 lo deja en systemctl --failed)" {
    f=$R/usr/lib/systemd/system/systemd-loop@.service.d/10-ranitax-vivo.conf
    grep -qx '\[Unit\]' "$f"
    grep -qx 'ConditionPathExists=!/run/archiso' "$f"
}
