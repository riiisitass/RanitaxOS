#!/usr/bin/env bash
# RanitaxOS: disco de 40 GB que parece tener Windows, para probar el instalador en la VM (Task 11).
# Uso (dentro de WSL, como builder):  bash vm/fakewin.sh <salida.vdi>
#
# GPT con: ESP FAT32 de 300 MB con EFI/Microsoft/Boot/bootmgfw.efi (os-prober lo detecta como
# "Windows Boot Manager": prueba efi/20microsoft), MSR de 16 MB, NTFS de 10 GB con Windows/System32/
# y ~30 GB libres. Se arma en un archivo disperso en ext4 y se convierte a VDI dinámico (solo ocupa lo escrito).
set -euo pipefail

OUT=${1:?uso: fakewin.sh <salida.vdi>}
W=/srv/ranitax-vm
IMG=$W/fakewin.img
MNT=$W/mnt

msg() { printf '\e[1;32m==>\e[0m %s\n' "$*"; }

sudo install -d -o "$USER" -g "$USER" "$W"
rm -f "$IMG"
truncate -s 40G "$IMG"

msg "Particionando (GPT)"
sgdisk -Z "$IMG" >/dev/null
sgdisk -n 1:1MiB:+300MiB -t 1:EF00 -c 1:"EFI system partition" \
       -n 2:0:+16MiB     -t 2:0C01 -c 2:"Microsoft reserved partition" \
       -n 3:0:+10GiB     -t 3:0700 -c 3:"Basic data partition" "$IMG" >/dev/null

LOOP=$(sudo losetup --find --show --partscan "$IMG")
cleanup() {
    mountpoint -q "$MNT" && sudo umount "$MNT"
    sudo losetup -d "$LOOP" 2>/dev/null || true
}
trap cleanup EXIT
# udev de WSL a veces tarda en crear los nodos de las particiones.
for _ in $(seq 20); do [[ -b ${LOOP}p3 ]] && break; sleep 0.5; done
[[ -b ${LOOP}p3 ]] || { echo "No aparecieron las particiones de $LOOP" >&2; exit 1; }

msg "ESP con el cargador de Windows"
sudo mkfs.fat -F32 -n SYSTEM "${LOOP}p1" >/dev/null
sudo mkdir -p "$MNT"
sudo mount "${LOOP}p1" "$MNT"
sudo mkdir -p "$MNT/EFI/Microsoft/Boot"
# Un archivo con la firma PE basta para os-prober (solo comprueba que exista).
printf 'MZ RanitaxOS fakewin: no es un cargador real\n' | sudo tee "$MNT/EFI/Microsoft/Boot/bootmgfw.efi" >/dev/null
sudo umount "$MNT"

msg "NTFS de 10 GB con Windows/System32"
sudo mkntfs -Q -L Windows "${LOOP}p3" >/dev/null 2>&1
sudo ntfs-3g "${LOOP}p3" "$MNT"
sudo mkdir -p "$MNT/Windows/System32"
sudo umount "$MNT"

sudo losetup -d "$LOOP"
trap - EXIT

msg "Comprobando la tabla"
sgdisk -p "$IMG" | tail -4

msg "Convirtiendo a VDI dinámico: $OUT"
mkdir -p "$(dirname "$OUT")"
rm -f "$OUT"
qemu-img convert -f raw -O vdi "$IMG" "$OUT"
rm -f "$IMG"
ls -lh "$OUT"
