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
    unset STUB_RUNNING STUB_INACTIVE STUB_GLX STUB_EFI STUB_CURL_BODY STUB_ASUS_BATT STUB_DF_AVAIL
    unset STUB_SY_OUT STUB_SY_RC STUB_SY_SLEEP STUB_NMCLI RIBBIT_SYNC_TIMEOUT STUB_NET STUB_QU STUB_SI STUB_INSTALLED STUB_SNAPPER_CREATE STUB_SNAPSHOTS STUB_FINDMNT STUB_ORPHANS STUB_SBCTL_FAIL STUB_TEMA_RC STUB_TEMA_ERR
}

# Llamadas registradas por los stubs, en orden.
calls() { cat "$CALLS"; }
called() { grep -qF -- "$1" "$CALLS"; }

# Sistema "sano" para doctor: AMD + NVIDIA con RTD3, zram, ntsync, EFI. Las pruebas quitan lo que necesiten.
fixture_sistema() {
    local r=$RIBBIT_ROOT
    mkdir -p "$r/sys/bus/pci/devices/0000:05:00.0/power" "$r/sys/bus/pci/devices/0000:01:00.0/power" "$r/proc/driver/nvidia" "$r/dev/dri" "$r/sys/firmware/efi/efivars" "$r/sys/class/dmi/id"
    echo 0x1002 > "$r/sys/bus/pci/devices/0000:05:00.0/vendor"; echo 0x030000 > "$r/sys/bus/pci/devices/0000:05:00.0/class"
    echo 0x10de > "$r/sys/bus/pci/devices/0000:01:00.0/vendor"; echo 0x030200 > "$r/sys/bus/pci/devices/0000:01:00.0/class"
    echo suspended > "$r/sys/bus/pci/devices/0000:01:00.0/power/runtime_status"
    echo "NVRM version: NVIDIA UNIX Open Kernel Module  580.0" > "$r/proc/driver/nvidia/version"
    touch "$r/dev/ntsync" "$r/dev/dri/ranitax-dgpu" "$r/dev/tpmrm0"
    printf '\0\0\0\0\1' > "$r/sys/firmware/efi/efivars/SecureBoot-8be4df61-93ca-11d2-aa0d-00e098032b8c"
    printf 'Filename	Type	Size	Used	Priority
/dev/zram0	partition	8000000	0	100
' > "$r/proc/swaps"
    echo "ASUSTeK COMPUTER INC." > "$r/sys/class/dmi/id/sys_vendor"
}
# Llaves de sbctl creadas y su PK enrolado (dueño = /var/lib/sbctl/GUID, en orden mixto tras 32 bytes).
pk_propio() {
    mkdir -p "$RIBBIT_ROOT/var/lib/sbctl" "$RIBBIT_ROOT/sys/firmware/efi/efivars"
    printf '77196db1-c09e-4f8a-84bd-d14b21b0d5b3' > "$RIBBIT_ROOT/var/lib/sbctl/GUID"
    { head -c 32 /dev/zero; printf '\xb1\x6d\x19\x77\x9e\xc0\x8a\x4f\x84\xbd\xd1\x4b\x21\xb0\xd5\xb3'; head -c 64 /dev/zero; } \
        > "$RIBBIT_ROOT/sys/firmware/efi/efivars/PK-8be4df61-93ca-11d2-aa0d-00e098032b8c"
}
sin_nvidia() {
    rm -rf "$RIBBIT_ROOT/sys/bus/pci/devices/0000:01:00.0" "$RIBBIT_ROOT/proc/driver/nvidia" "$RIBBIT_ROOT/dev/dri/ranitax-dgpu"
}
