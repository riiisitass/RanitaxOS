#!/usr/bin/env bats
# Task 10: configuración de Calamares de ranitax-installer y parche de particiones.
# Ejecutar dentro de WSL como builder, desde la raíz del repo:  bats tests/installer/

setup() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    C=pkgs/ranitax-installer/root/etc/calamares
    M=$C/modules
}

# Contenido de los archivos sin las líneas de comentario (los comentarios explican lo que NO se usa).
sin_comentarios() { cat "$@" | grep -v '^[[:space:]]*#'; }

# Valor de una clave (ruta separada por puntos) de un YAML, como JSON.
yget() { python3 -c 'import sys, json, yaml
d = yaml.safe_load(open(sys.argv[1]))
for k in sys.argv[2].split("."):
    d = d[int(k)] if isinstance(d, list) else d[k]
print(json.dumps(d))' "$1" "$2"; }

@test "todos los .conf y branding.desc son YAML válidos" {
    for f in "$C"/settings.conf "$M"/*.conf "$C"/branding/ranitax/branding.desc; do
        python3 -c 'import sys, yaml; yaml.safe_load(open(sys.argv[1]))' "$f" || { echo "YAML inválido: $f"; return 1; }
    done
}

@test "están los módulos que pide el plan" {
    for m in welcome partition users unpackfs mount fstab bootloader services-systemd shellprocess-post \
             locale keyboard displaymanager; do
        [ -f "$M/$m.conf" ] || { echo "falta $m.conf"; return 1; }
    done
}

@test "settings.conf: post-install es el último paso antes de desmontar y usa la marca ranitax" {
    [ "$(yget "$C/settings.conf" branding)" = '"ranitax"' ]
    run python3 -c 'import yaml
s = yaml.safe_load(open("'"$C"'/settings.conf"))
ex = [x for p in s["sequence"] for k, v in p.items() if k == "exec" for x in v]
print(" ".join(ex))'
    [[ $output == *"bootloader shellprocess@post umount" ]]
    [[ $output == *"unpackfs"*"fstab"*"users"* ]]
    [[ $output != *initcpio* ]]   # los HOOKS vienen de ranitax-settings; mkinitcpio lo corre post-install
}

@test "partition.conf: Btrfs, ESP en /boot/efi, sin swap de partición ni LUKS" {
    [ "$(yget "$M/partition.conf" defaultFileSystemType)" = '"btrfs"' ]
    [ "$(yget "$M/partition.conf" efi.mountPoint)" = '"/boot/efi"' ]
    [ "$(yget "$M/partition.conf" userSwapChoices)" = '["none"]' ]
    [ "$(yget "$M/partition.conf" allowManualPartitioning)" = true ]
    [ "$(yget "$M/partition.conf" enableLuksAutomatedPartitioning)" = false ]
}

@test "mount.conf: los seis subvolúmenes y compress=zstd:1,noatime sin nodatacow" {
    run python3 -c 'import yaml
m = yaml.safe_load(open("'"$M"'/mount.conf"))
print(" ".join(f"{s["subvolume"]}={s["mountPoint"]}" for s in m["btrfsSubvolumes"]))'
    [ "$output" = "/@=/ /@home=/home /@cache=/var/cache /@log=/var/log /@snapshots=/.snapshots /@swap=/swap" ]
    run python3 -c 'import yaml
m = yaml.safe_load(open("'"$M"'/mount.conf"))
print([o["options"] for o in m["mountOptions"] if o["filesystem"] == "btrfs"][0])'
    [[ $output == *noatime* && $output == *compress=zstd:1* ]]
    ! sin_comentarios "$M/mount.conf" "$M/fstab.conf" | grep -q nodatacow || false
}

@test "users.conf: sin contraseña de root, mínimo 6 y los grupos del plan" {
    [ "$(yget "$M/users.conf" setRootPassword)" = false ]
    [ "$(yget "$M/users.conf" passwordRequirements.minLength)" = 6 ]
    [ "$(yget "$M/users.conf" allowWeakPasswords)" = false ]
    run python3 -c 'import yaml
u = yaml.safe_load(open("'"$M"'/users.conf"))
print(" ".join(g["name"] if isinstance(g, dict) else g for g in u["defaultGroups"]))'
    for g in wheel audio video input gamemode storage network; do
        [[ " $output " == *" $g "* ]] || { echo "falta el grupo $g"; return 1; }
    done
    ! sin_comentarios $(find pkgs/ranitax-installer -type f) | grep -q NOPASSWD || false
}

@test "users.conf: inicio de sesión automático opcional y apagado por defecto" {
    [ "$(yget "$M/users.conf" displayAutologin)" = true ]
    [ "$(yget "$M/users.conf" doAutologin)" = false ]
}

@test "Calamares en es_MX usa la traducción completa de es, sin «minombredeusuario»" {
    tar=$(ls ~/.ranitax/sources/calamares-3.4.2.tar.gz 2>/dev/null) || skip "falta la fuente de Calamares (build-repo.sh)"
    tmp=$(mktemp -d)
    tar -xzf "$tar" -C "$tmp" calamares-3.4.2/lang/calamares_es.ts calamares-3.4.2/lang/calamares_es_MX.ts         calamares-3.4.2/lang/python/es/LC_MESSAGES/python.po calamares-3.4.2/lang/python/es_MX/LC_MESSAGES/python.po
    srcdir=$tmp _pkgname=calamares pkgver=3.4.2
    eval "$(sed -n '/^prepare() {/,/^}/p' pkgs/aur/calamares/PKGBUILD | sed 's/^  patch .*//')"
    prepare
    ts=$tmp/calamares-3.4.2/lang/calamares_es_MX.ts
    run grep -c 'type="unfinished"' "$ts"
    [ "$output" = 0 ]
    grep -q '<TS language="es_MX"' "$ts"
    ! grep -q minombredeusuario "$ts" || false
    rm -rf "$tmp"
}

@test "bootloader.conf: GRUB, id RanitaxOS y sin pisar BOOTX64.EFI" {
    [ "$(yget "$M/bootloader.conf" efiBootLoader)" = '"grub"' ]
    [ "$(yget "$M/bootloader.conf" efiBootloaderId)" = '"RanitaxOS"' ]
    [ "$(yget "$M/bootloader.conf" installEFIFallback)" = false ]
}

@test "bootloader.conf usa ranitax-grub-install (módulos dentro y sin shim para Secure Boot)" {
    local w="pkgs/ribbit/ranitax-grub-install"
    [ "$(yget "$M/bootloader.conf" grubInstall)" = '"ranitax-grub-install"' ]
    grep -q 'install -Dm755 ranitax-grub-install' "pkgs/ribbit/PKGBUILD"
    grep -q -- '--disable-shim-lock' "$w"
    run bash -n "$w"
    [ "$status" -eq 0 ]
    local mods
    mods=$(sed -n '/^MODULOS=(/,/^)/p' "$w")
    for m in btrfs part_gpt fat ntfs chain linux normal configfile search gfxterm png font regexp; do
        [[ " $(tr -s '
 ' ' ' <<<"$mods") " == *" $m "* ]] || { echo "falta el módulo $m"; return 1; }
    done
}

@test "la ESP se monta legible sin root (ribbit secureboot revisa grubx64.efi)" {
    run yget "$M/mount.conf" mountOptions.1.options
    [[ $output == *fmask=0133* && $output == *dmask=0022* ]]
}

@test "unpackfs copia el squashfs limpio del live y post-install corre en el chroot" {
    [ "$(yget "$M/unpackfs.conf" unpack.0.source)" = '"/run/archiso/airootfs/"' ]
    [ "$(yget "$M/shellprocess-post.conf" dontChroot)" = false ]
    [ "$(yget "$M/shellprocess-post.conf" script.0.command)" = '"/usr/lib/ranitax/installer/post-install"' ]
}

@test "sin geolocalización ni comprobación de internet (§3.10)" {
    ! sin_comentarios "$M"/*.conf | grep -qi geoip || false
    ! sin_comentarios "$M/welcome.conf" | grep -q internet || false
}

@test "la pantalla Antes de empezar trae los pasos de §3.9 y la marca usa la paleta" {
    f=$C/branding/ranitax/antes-de-empezar.qml
    for t in manage-bde "powercfg /h off" RealTimeIsUniversal "USB de recuperación" "60 GB" "espacio libre"; do
        grep -qF "$t" "$f" || { echo "falta: $t"; return 1; }
    done
    run python3 tests/config/palette-check.py --css "$C/branding/ranitax/branding.desc" "$f" "$C/branding/ranitax/show.qml"
    echo "$output"
    [ "$status" -eq 0 ]
}

@test "ranitax-installer no depende de calamares y el live los trae a los dos" {
    ! grep -Eq "^depends=.*'calamares'" pkgs/ranitax-installer/PKGBUILD || false
    grep -q "'os-prober'" pkgs/ranitax-installer/PKGBUILD
    grep -qx calamares profile/packages.x86_64
    grep -qx ranitax-installer profile/packages.x86_64
}

@test "el parche de Calamares se aplica a 3.4.2 y oculta Junto a y Borrar con Windows" {
    p=pkgs/aur/calamares/ranitax-particiones.patch
    grep -q "ranitax-particiones.patch" pkgs/aur/calamares/PKGBUILD
    grep -q 'patch -Np1 -i "$srcdir/ranitax-particiones.patch"' pkgs/aur/calamares/PKGBUILD
    [ "$(sha256sum "$p" | cut -d' ' -f1)" = "$(grep -A1 '^sha256sums' pkgs/aur/calamares/PKGBUILD | tail -1 | tr -d " ')")" ]
    tar=$(ls ~/.ranitax/sources/calamares-3.4.2.tar.gz 2>/dev/null) || skip "falta la fuente de Calamares (build-repo.sh)"
    tmp=$(mktemp -d)
    tar -xzf "$tar" -C "$tmp" calamares-3.4.2/src/modules/partition/gui/ChoicePage.cpp
    run patch -d "$tmp/calamares-3.4.2" -p1 --dry-run -i "$PWD/$p"
    rm -rf "$tmp"
    echo "$output"
    [ "$status" -eq 0 ]
    grep -q '^+    force_uncheck( m_grp, m_alongsideButton );' "$p"
    grep -q '^+        force_uncheck( m_grp, m_eraseButton );' "$p"
}

@test "parche de Calamares: «Atrás» no lee la ESP -1, la barra se llama «Ahora» y avisa si no hay espacio libre" {
    p=pkgs/aur/calamares/ranitax-particiones.patch
    grep -q '^+        else if ( efiSystemPartitions.count() > 1 && m_efiComboBox && m_efiComboBox->currentIndex() >= 0' "$p"
    grep -q '^-        else if ( efiSystemPartitions.count() > 1 && m_efiComboBox )' "$p"
    ! grep -q '^+.*«Actual»' "$p" || false
    [ "$(grep -c '^+.*En la barra «Ahora»' "$p")" -eq 2 ]
    grep -q '^+.*no tiene espacio libre' "$p"
    grep -q '^+.*encoge C: desde Windows' "$p"
    grep -q '^+.*<strong>Particionado ' "$p"
}

@test "el paquete construido instala post-install ejecutable y la config en /etc/calamares" {
    pkg=$(ls /srv/ranitax-repo/ranitax-installer-*.pkg.tar.zst 2>/dev/null | sort -V | tail -1)
    [ -n "$pkg" ] || skip "falta construir ranitax-installer (build-repo.sh)"
    run bsdtar -tvf "$pkg" usr/lib/ranitax/installer/post-install
    [[ $output == -rwxr-xr-x* ]]
    run bsdtar -tf "$pkg"
    grep -qx 'etc/calamares/settings.conf' <<<"$output"
    grep -qx 'etc/calamares/branding/ranitax/branding.desc' <<<"$output"
}

@test "branding: la barra lateral QML existe, usa la paleta y no carga Shapes ni Effects" {
    local b=$C/branding/ranitax
    grep -qx 'sidebar:    qml' "$b/branding.desc"
    [ -f "$b/calamares-sidebar.qml" ]
    ! grep -qE 'import QtQuick\.(Shapes|Effects)' "$b/calamares-sidebar.qml"
    run python3 tests/config/palette-check.py --css "$b/calamares-sidebar.qml"
    echo "$output"
    [ "$status" -eq 0 ]
}
