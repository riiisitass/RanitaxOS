# Ayudas comunes de los tests de ribbit.
setup_ribbit() {
    REPO_ROOT=$(cd "$BATS_TEST_DIRNAME/../.." && pwd)
    RIBBIT="$REPO_ROOT/pkgs/ribbit/ribbit"
    export RIBBIT_ROOT="$BATS_TEST_TMPDIR/root"
    mkdir -p "$RIBBIT_ROOT/var/lib/pacman" "$RIBBIT_ROOT/etc" "$RIBBIT_ROOT/boot/grub"
    printf '[options]\nArchitecture = auto\nSigLevel = Required DatabaseOptional\n\n[ranitax]\nSigLevel = Required\nServer = https://ejemplo.invalid/$repo\n\n[core]\nInclude = /etc/pacman.d/mirrorlist\n' \
        > "$RIBBIT_ROOT/etc/pacman.conf"
    export CALLS="$BATS_TEST_TMPDIR/calls"
    : > "$CALLS"
    # Copia en ext4: en /mnt/c (disco de Windows) no se puede hacer chmod.
    cp -r "$BATS_TEST_DIRNAME/stubs" "$BATS_TEST_TMPDIR/stubs"
    chmod +x "$BATS_TEST_TMPDIR"/stubs/*
    export PATH="$BATS_TEST_TMPDIR/stubs:$PATH"
    export RIBBIT_NO_ROOT=1
    unset HYPRLAND_INSTANCE_SIGNATURE SUDO_USER
    unset STUB_NET STUB_QU STUB_SI STUB_INSTALLED STUB_SNAPPER_CREATE STUB_SNAPSHOTS STUB_FINDMNT STUB_ORPHANS
}

# Llamadas registradas por los stubs, en orden.
calls() { cat "$CALLS"; }
called() { grep -qF -- "$1" "$CALLS"; }
