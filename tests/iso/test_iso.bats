#!/usr/bin/env bats
# Task 9: perfil archiso y la ISO.
# Ejecutar dentro de WSL como builder, desde la raíz del repo:  bats tests/iso/
# Los tests de "la ISO …" necesitan antes ./build.sh (y ./build.sh --test, que se construye en la Task 11);
# si falta una ISO, se saltan con aviso. Las ISOs viven en /srv/ranitax-iso/out (RANITAX_ISO_OUT).

setup_file() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    export RANITAX_REPO=$PWD
    # Extrae una vez, por ISO, la lista del sfs y lo que los tests necesitan leer.
    O=${RANITAX_ISO_OUT:-/srv/ranitax-iso/out}
    for kind in release test; do
        iso=$(ls "$O"/ranitaxos-*-x86_64.iso 2>/dev/null | grep -v -- '-test-' | sort | tail -1)
        [[ $kind == test ]] && iso=$(ls "$O"/ranitaxos-*-test-x86_64.iso 2>/dev/null | sort | tail -1)
        [[ -n $iso ]] || continue
        d=$BATS_FILE_TMPDIR/$kind; mkdir -p "$d"
        echo "$iso" > "$d/iso"
        bsdtar -xf "$iso" -C "$d" ranitax/x86_64/airootfs.sfs
        unsquashfs -lc "$d/ranitax/x86_64/airootfs.sfs" | sed 's|^squashfs-root||' > "$d/list"
        unsquashfs -q -n -f -d "$d/root" "$d/ranitax/x86_64/airootfs.sfs" \
            'var/lib/pacman/local' 'etc/sddm.conf.d' 'etc/mkinitcpio.conf.d' 'usr/lib/os-release' \
            'etc/pacman.conf' 'etc/passwd' 'etc/shadow' 'etc/sudoers.d' 'usr/lib/sddm/sddm.conf.d' >/dev/null
        rm -f "$d/ranitax/x86_64/airootfs.sfs"
        chmod -R u+w "$d"   # bsdtar/unsquashfs dejan archivos de solo lectura y bats no podría limpiarlos
    done
}

setup() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    P=profile
}

iso_dir() {  # <release|test>
    D=$BATS_FILE_TMPDIR/$1
    [[ -f $D/iso ]] || skip "falta la ISO $1 (./build.sh$([[ $1 == test ]] && echo ' --test'))"
    ISO=$(<"$D/iso")
}

paquetes() { ls "$D/root/var/lib/pacman/local" | sed -E 's/-[^-]+-[^-]+$//'; }

# --- Perfil (sin construir) ---

@test "profiledef: nombre, etiqueta, carpeta, arranque UEFI+BIOS y squashfs con zstd" {
    f=$P/profiledef.sh
    grep -qx 'iso_name="ranitaxos"' "$f"
    grep -q '^iso_label="RANITAX_\$(date' "$f"
    grep -qx 'install_dir="ranitax"' "$f"
    grep -q "'bios.syslinux'" "$f"
    grep -q "'uefi.systemd-boot'" "$f"
    grep -qx 'airootfs_image_type="squashfs"' "$f"
    grep -q "^airootfs_image_tool_options=('-comp' 'zstd'" "$f"
}

@test "pacman.conf del perfil: orden de Global Constraints y [ranitax] con firma obligatoria" {
    for f in $P/pacman.conf $P/airootfs/etc/pacman.conf; do
        run grep -oE '^\[[a-z-]+\]' "$f"
        [ "$(tr '\n' ' ' <<<"$output")" = "[options] [ranitax] [core] [extra] [multilib] [cachyos] " ] || { echo "$f: $output"; return 1; }
        sed -n '/^\[ranitax\]/,/^\[/p' "$f" | grep -qx 'SigLevel = Required'
        ! grep -q '^\[ranitax-testing\]' "$f" || false
    done
}

@test "packages.x86_64: kernel CachyOS explícito, sin el de Arch y sin testkit" {
    f=$P/packages.x86_64
    for p in linux-cachyos linux-cachyos-nvidia-open linux-cachyos-lts linux-cachyos-lts-nvidia-open \
             ranitax-settings ranitax-desktop ranitax-sddm-theme ranitax-keyring calamares os-prober \
             asusctl supergfxctl rog-control-center virtualbox-guest-utils cage mkinitcpio-archiso; do
        grep -qx "$p" "$f" || { echo "falta $p"; return 1; }
    done
    ! grep -qxE 'linux|linux-headers|virtualbox-guest-utils-nox|archinstall|ranitax-testkit|ranitax-break' "$f" || false
}

@test "el drop-in de archiso se lee después de ranitax.conf (si no, el live pierde sus hooks)" {
    ls $P/airootfs/etc/mkinitcpio.conf.d/
    [ ! -e $P/airootfs/etc/mkinitcpio.conf.d/archiso.conf ]
    f=$P/airootfs/etc/mkinitcpio.conf.d/zz-archiso.conf
    grep -q '^HOOKS=(.*archiso.*)' "$f"
    [[ zz-archiso.conf > ranitax.conf ]]
}

@test "el airootfs no trae archivos de paquetes que no sean respaldo (pacstrap fallaría por conflicto)" {
    for f in etc/locale.conf etc/vconsole.conf etc/mkinitcpio.conf.d/ranitax.conf; do
        [ ! -e "$P/airootfs/$f" ] || { echo "sobra $f"; return 1; }
    done
}

@test "live: autologin solo en 00-live-autologin.conf, con sesión ranitax" {
    f=$P/airootfs/etc/sddm.conf.d/00-live-autologin.conf
    grep -qx '\[Autologin\]' "$f"
    grep -qx 'User=liveuser' "$f"
    grep -qx 'Session=ranitax' "$f"
    grep -qx 'Relogin=false' "$f"
}

@test "live: acceso al instalador (Rofi, notificación al entrar y botón de Waybar solo en el live)" {
    d=$P/airootfs
    grep -qx 'Exec=ranitax-install' "$d/usr/share/applications/ranitax-install.desktop"
    grep -qx 'Name=Instalar RanitaxOS' "$d/usr/share/applications/ranitax-install.desktop"
    grep -qx 'StartupWMClass=io.calamares.calamares' "$d/usr/share/applications/ranitax-install.desktop"
    grep -q 'ranitax-live-welcome' "$d/etc/xdg/autostart/ranitax-welcome.desktop"
    w=pkgs/ranitax-desktop/root/etc/skel/.config/waybar/config.jsonc
    [ "$(jq -r '."custom/install"."exec-if"' "$w")" = "test -d /run/archiso" ]
    jq -e '."modules-right" | index("custom/install")' "$w"
}

@test "ranitax-install abre Calamares como root conservando la pantalla Wayland" {
    f=$P/airootfs/usr/local/bin/ranitax-install
    grep -q 'WAYLAND_DISPLAY' "$f"
    # En VMs la sesión pide LIBGL_ALWAYS_SOFTWARE: sin pasarlo a root, Calamares cae con un error fatal de Wayland.
    grep -q 'LIBGL_ALWAYS_SOFTWARE' "$f"
    grep -q 'calamares' "$f"
    grep -q '"/usr/local/bin/ranitax-install"\]="0:0:755"' $P/profiledef.sh
}

@test "live: sesión de modo seguro con cage y renderizado por software" {
    f=$P/airootfs/usr/share/wayland-sessions/ranitax-safe.desktop
    grep -qx 'Name=RanitaxOS (modo seguro)' "$f"
    grep -q '^Exec=env WLR_RENDERER=pixman cage -- ' "$f"
}

@test "sudoers del live: 0440 en profiledef, NOPASSWD solo para liveuser" {
    grep -qx 'liveuser ALL=(ALL:ALL) NOPASSWD: ALL' $P/airootfs/etc/sudoers.d/10-liveuser
    grep -q '"/etc/sudoers.d/10-liveuser"\]="0:0:440"' $P/profiledef.sh
    grep -q '"liveuser"' $P/airootfs/etc/polkit-1/rules.d/49-liveuser.rules
}

@test "menús de arranque: títulos de RanitaxOS, modo compatible con nomodeset, syslinux sin tildes" {
    grep -rqx 'title    Probar o instalar RanitaxOS' $P/efiboot/loader/entries/
    run grep -rl 'nomodeset' $P/efiboot/loader/entries/
    grep -q 'modo compatible' "$output"
    grep -q 'MENU LABEL Probar o instalar RanitaxOS (modo compatible)' $P/syslinux/archiso_sys-linux.cfg
    ! grep -rP '[^\x00-\x7F]' $P/syslinux/*.cfg || false
    ! grep -rq 'vmlinuz-linux$\|initramfs-linux.img' $P/efiboot $P/syslinux || false
}

@test "SDDM elige RanitaxOS como sesión inicial (state.conf vía tmpfiles)" {
    t=pkgs/ranitax-sddm-theme/root/usr/lib/tmpfiles.d/ranitax-sddm.conf
    grep -qx 'C /var/lib/sddm/state.conf - - - - /usr/share/ranitax/sddm-state.conf' "$t"
    s=pkgs/ranitax-sddm-theme/root/usr/share/ranitax/sddm-state.conf
    grep -qx 'Session=/usr/share/wayland-sessions/ranitax.desktop' "$s"
    r=$(mktemp -d)
    mkdir -p "$r/usr/share/ranitax" "$r/var/lib/sddm" "$r/usr/lib/tmpfiles.d"
    cp "$s" "$r/usr/share/ranitax/"
    # systemd-tmpfiles >= 248 interpreta una ruta de config posicional como relativa a --root (buscaría
    # $r/pkgs/… y no existe). Portable: se copia el .conf dentro del root falso y se procesan los de ahí.
    cp "$t" "$r/usr/lib/tmpfiles.d/"
    SYSTEMD_LOG_LEVEL=err systemd-tmpfiles --create --root="$r"
    grep -qx 'Session=/usr/share/wayland-sessions/ranitax.desktop' "$r/var/lib/sddm/state.conf"
    echo 'Session=/usr/share/wayland-sessions/otra.desktop' > "$r/var/lib/sddm/state.conf"
    SYSTEMD_LOG_LEVEL=err systemd-tmpfiles --create --root="$r"
    grep -q otra "$r/var/lib/sddm/state.conf"   # la elección del usuario no se pisa
    rm -rf "$r"
}

@test "build-iso.sh: testkit y [ranitax-testing] solo con TEST=1 (y el perfil del repo nunca cambia)" {
    [[ -f /srv/ranitax-repo/ranitax.db.tar.gz ]] || skip "falta [ranitax] (scripts/build-repo.sh)"
    w=$(mktemp -d)
    before=$(git status --porcelain profile)
    RANITAX_PREPARE_ONLY=1 RANITAX_WORK=$w/rel bash scripts/build-iso.sh
    ! grep -qx ranitax-testkit "$w/rel/profile/packages.x86_64" || false
    ! grep -qF "[ranitax-testing]" "$w/rel/profile/pacman.conf" "$w/rel/profile/airootfs/etc/pacman.conf" || false
    TEST=1 RANITAX_PREPARE_ONLY=1 RANITAX_WORK=$w/test bash scripts/build-iso.sh
    grep -qx ranitax-testkit "$w/test/profile/packages.x86_64"
    sed -n '/^\[ranitax-testing\]/,/^\[/p' "$w/test/profile/pacman.conf" | grep -qx 'SigLevel = Required'
    grep -q '^\[ranitax-testing\]' "$w/test/profile/airootfs/etc/pacman.conf"
    [ -d "$w/test/profile/airootfs/opt/ranitax/repo-testing" ]
    [ -f "$w/rel/profile/airootfs/opt/ranitax/repo/ranitax.db.tar.gz" ]
    [ -f "$w/rel/profile/airootfs/opt/ranitax/repo/ranitax.db.tar.gz.sig" ]
    # Sin duplicados (decisión del autor, Task 9): lo que el live ya instala no se copia otra vez al repositorio.
    ! ls "$w/rel/profile/airootfs/opt/ranitax/repo" | grep -q '^heroic-games-launcher-bin-' || false
    ! ls "$w/rel/profile/airootfs/opt/ranitax/repo" | grep -q '^ranitax-desktop-' || false
    # El menú BIOS usa el fondo generado por art/render.sh, no el de archiso.
    cmp -s out/art/syslinux-splash.png "$w/rel/profile/syslinux/splash.png"
    [ "$(git status --porcelain profile)" = "$before" ]
    rm -rf "$w"
}

@test "build-iso.sh limpia un build cortado sin entrar en montajes que quedaron colgados" {
    # Un mkarchiso interrumpido deja /dev, /proc y /sys montados dentro de work/: borrar a través de ellos
    # borró nodos del /dev real de WSL (Task 9). Aquí, un directorio "del host" montado con bind y un testigo.
    w=$(mktemp -d); host=$(mktemp -d); echo vivo > "$host/testigo"
    mkdir -p "$w/work/x86_64/airootfs/dev"
    sudo mount --bind "$host" "$w/work/x86_64/airootfs/dev"
    RANITAX_CLEAN_ONLY=1 RANITAX_WORK=$w bash scripts/build-iso.sh || true
    if mountpoint -q "$w/work/x86_64/airootfs/dev"; then sudo umount "$w/work/x86_64/airootfs/dev"; fi
    run cat "$host/testigo"
    sudo rm -rf --one-file-system "$w" "$host"
    [ "$output" = vivo ]
    [ ! -e "$w/work" ]
}

@test "ranitax-testkit: sshd solo con llave, sin root, llaves solo en /etc/ssh/ranitax-testkit y activo tras preset-all" {
    d=pkgs/testing/ranitax-testkit
    c=$d/root/etc/ssh/sshd_config.d/90-ranitax-testkit.conf
    grep -qx 'PermitRootLogin no' "$c"
    grep -qx 'PasswordAuthentication no' "$c"
    grep -qx 'KbdInteractiveAuthentication no' "$c"
    # Nunca las llaves del HOME del usuario (~/.ssh): solo la de pruebas en /etc/ssh/ranitax-testkit.
    ! grep -qE '^AuthorizedKeysFile.*(%h|~)/\.ssh' "$c" || false
    grep -qx "enable sshd.service" "$d/root/usr/lib/systemd/system-preset/50-ranitax-testkit.preset"
    grep -qx "AuthorizedKeysFile /etc/ssh/ranitax-testkit/authorized_keys" "$c"
    cmp "$d/root/etc/ssh/ranitax-testkit/authorized_keys" vm/ranitax-test.pub
    grep -qx 'vm/ranitax-test' .gitignore
    [ ! -e vm/ranitax-test ] || ! git ls-files --error-unmatch vm/ranitax-test 2>/dev/null
}

# --- La ISO construida ---

@test "la ISO de release existe, mide < 5 GiB y su .sha256 y .sig son válidos" {
    iso_dir release
    [ "$(stat -c %s "$ISO")" -lt $((5 * 1024 ** 3)) ]
    (cd "$(dirname "$ISO")" && sha256sum -c "$(basename "$ISO").sha256")
    GNUPGHOME=$HOME/.ranitax/gnupg gpg --batch --verify "$ISO.sig" "$ISO"
}

@test "la ISO trae ribbit, hyprland.lua, el repositorio y os-release de RanitaxOS" {
    iso_dir release
    for p in /usr/bin/ribbit /etc/skel/.config/hypr/hyprland.lua /opt/ranitax/repo/ranitax.db.tar.gz \
             /usr/share/sddm/themes/ranitax/Main.qml; do
        grep -qx "$p" "$D/list" || { echo "falta $p"; return 1; }
    done
    grep -qx 'ID=ranitaxos' "$D/root/usr/lib/os-release"
}

@test "la ISO arranca con el kernel CachyOS y no trae el kernel de Arch" {
    iso_dir release
    run bsdtar -tf "$ISO"
    grep -qx 'ranitax/boot/x86_64/vmlinuz-linux-cachyos' <<<"$output"
    ! grep -qx 'ranitax/boot/x86_64/vmlinuz-linux' <<<"$output" || false
    paquetes | grep -qx linux-cachyos
    ! paquetes | grep -qx linux || false
}

@test "la ISO de release no trae testkit ni ranitax-break; la de test sí trae testkit" {
    iso_dir release
    ! paquetes | grep -qxE 'ranitax-testkit|ranitax-break' || false
    ! grep -q ranitax-testing "$D/root/etc/pacman.conf" || false
    iso_dir test
    paquetes | grep -qx ranitax-testkit
    ! paquetes | grep -qx ranitax-break || false
}

@test "en la ISO solo 00-live-autologin.conf activa [Autologin] (User=liveuser)" {
    for k in release test; do
        iso_dir $k
        grep -qx 'User=liveuser' "$D/root/etc/sddm.conf.d/00-live-autologin.conf"
        # default.conf de SDDM trae [Autologin] vacío: cuenta solo un User= con valor.
        run grep -rlE '^User=.+' "$D/root/etc/sddm.conf.d" "$D/root/usr/lib/sddm/sddm.conf.d"
        [ "$output" = "$D/root/etc/sddm.conf.d/00-live-autologin.conf" ]
    done
}

@test "en la ISO el último drop-in de mkinitcpio es el de archiso y root está bloqueado" {
    iso_dir release
    [ "$(ls "$D/root/etc/mkinitcpio.conf.d" | sort | tail -1)" = zz-archiso.conf ]
    grep -E '^root:' "$D/root/etc/shadow" | cut -d: -f2 | grep -q '^[!*]'
    grep -q '^liveuser:' "$D/root/etc/passwd"
}
