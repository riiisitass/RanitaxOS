#!/usr/bin/env bash
# RanitaxOS: construye la ISO con mkarchiso a partir de profile/.
# Uso (dentro de WSL, como builder, después de scripts/build-repo.sh):  [TEST=1] bash scripts/build-iso.sh
#
# Nunca modifica profile/: trabaja sobre una copia en ext4 ($RANITAX_WORK, por defecto /srv/ranitax-iso/<release|test>):
#   - crea los enlaces simbólicos de profile/symlinks.txt (git en Windows no los guarda);
#   - copia [ranitax] dentro del live, en /opt/ranitax/repo (diseño: fases 1 y 1.5), con su base de datos firmada
#     pero SIN los paquetes que el live ya instala (decisión del autor: ahorra ~0,7 GB; ya están en el disco);
#   - con TEST=1: añade ranitax-testkit a packages.x86_64, [ranitax-testing] (SigLevel = Required) debajo de [ranitax]
#     en los dos pacman.conf, su copia en /opt/ranitax/repo-testing y "-test" en el nombre de la ISO.
# Resultado (en ext4, para no copiar ~4 GB a Windows en cada build): /srv/ranitax-iso/out/ranitaxos-<AAAA.MM.DD>[-test]-x86_64.iso
#   + .sha256 + .sig (firma de la llave de [ranitax]). La ISO queda siempre en out/ (o en RANITAX_ISO_OUT) y reemplaza a la anterior del mismo tipo.
# FAST=1: squashfs con zstd nivel 3 (más rápido y con menos RAM; ISO algo más grande) para builds de desarrollo.
# RANITAX_PREPARE_ONLY=1 solo prepara la copia del perfil (lo usan los tests).
set -euo pipefail

cd "$(dirname "$0")/.."

msg() { printf '\e[1;32m==>\e[0m %s\n' "$*"; }
die() { printf '\e[1;31mError:\e[0m %s\n' "$*" >&2; exit 1; }

TEST=${TEST:-0}
KIND="release"; ((TEST)) && KIND="test"
WORK=${RANITAX_WORK:-/srv/ranitax-iso/$KIND}
REPO=/srv/ranitax-repo
TREPO=/srv/ranitax-testing-repo
RDIR="$HOME/.ranitax"

[[ $WORK == /* && $WORK != / ]] || die "RANITAX_WORK debe ser una ruta absoluta: $WORK"
[[ -f $REPO/ranitax.db.tar.gz ]] || die "Falta [ranitax]: ejecuta antes scripts/build-repo.sh"
if ((TEST)); then
    [[ -f $TREPO/ranitax-testing.db.tar.gz ]] || die "Falta [ranitax-testing]: ejecuta antes scripts/build-repo.sh --testing"
fi

# Borra una carpeta de trabajo de mkarchiso sin cruzar nunca a otro sistema de archivos. Un build interrumpido
# deja /dev, /proc y /sys montados dentro (pacstrap): un rm -rf normal entra en ellos y borra nodos del /dev real.
clean_dir() {  # <carpeta>
    local d=$1 m
    [[ -e $d ]] || return 0
    while read -r m; do
        sudo umount -- "$m" 2>/dev/null || sudo umount -l -- "$m"
    done < <(findmnt -rn -o TARGET | grep -F -- "$d/" | sort -r)
    if findmnt -rn -o TARGET | grep -qF -- "$d/"; then
        die "Siguen montados sistemas de archivos dentro de $d; desmóntalos antes de construir."
    fi
    sudo rm -rf --one-file-system -- "$d"
}

# Inserta un bloque de repositorio justo antes de [core].
add_repo() {  # <pacman.conf> <nombre> <servidor>
    local tmp
    tmp=$(mktemp)
    awk -v n="$2" -v s="$3" '/^\[core\]$/ && !done { print "[" n "]"; print "SigLevel = Required"; print "Server = " s; print ""; done=1 } { print }' "$1" > "$tmp"
    mv "$tmp" "$1"
}

msg "Preparando el perfil ($KIND) en $WORK"
if [[ $WORK == /srv/* ]]; then sudo install -d -o "$USER" -g "$USER" "$(dirname "$WORK")"; fi
clean_dir "$WORK/work"
clean_dir "$WORK/iso"
if [[ ${RANITAX_CLEAN_ONLY:-0} == 1 ]]; then
    msg "Carpeta de trabajo limpia: $WORK"
    exit 0
fi
rm -rf -- "$WORK/profile"
mkdir -p "$WORK/profile"
cp -r profile/. "$WORK/profile/"
P=$WORK/profile
# El fondo del menú BIOS (syslinux) sale de art/render.sh, como el resto del arte; no está en git.
[[ -f out/art/syslinux-splash.png ]] || die "Falta out/art/syslinux-splash.png: ejecuta antes scripts/build-repo.sh"
install -m644 out/art/syslinux-splash.png "$P/syslinux/splash.png"

while read -r path arrow dest; do
    [[ -z $path || $path == \#* ]] && continue
    [[ $arrow == '->' && -n $dest ]] || die "symlinks.txt: línea inválida: $path $arrow $dest"
    mkdir -p "$(dirname "$P/airootfs/$path")"
    ln -sfn "$dest" "$P/airootfs/$path"
done < profile/symlinks.txt

mkdir -p "$P/airootfs/opt/ranitax"
cp -rL "$REPO" "$P/airootfs/opt/ranitax/repo"

if ((TEST)); then
    echo ranitax-testkit >> "$P/packages.x86_64"
    add_repo "$P/pacman.conf" ranitax-testing "file://$TREPO"
    add_repo "$P/airootfs/etc/pacman.conf" ranitax-testing "file:///opt/ranitax/repo-testing"
    cp -rL "$TREPO" "$P/airootfs/opt/ranitax/repo-testing"
    sed -i 's/^iso_version="\(.*\)"$/iso_version="\1-test"/' "$P/profiledef.sh"
fi
if [[ ${FAST:-0} == 1 ]]; then
    sed -i "s/'-Xcompression-level' '15'/'-Xcompression-level' '3'/" "$P/profiledef.sh"
fi

# Quita de las copias de los repositorios los paquetes que el live instala (pacman resuelve las dependencias).
dbtmp=$(mktemp -d)
sudo pacman --config "$P/pacman.conf" --dbpath "$dbtmp" -Sy >/dev/null
mapfile -t pkgs < <(grep -Ev '^\s*(#|$)' "$P/packages.x86_64")
mapfile -t live < <(sudo pacman --config "$P/pacman.conf" --dbpath "$dbtmp" -Sp --noconfirm --print-format '%n' "${pkgs[@]}")
clean_dir "$dbtmp"
((${#live[@]} > 100)) || die "pacman no resolvió la lista de paquetes del live"
declare -A en_live=()
for n in "${live[@]}"; do en_live[$n]=1; done
for f in "$P"/airootfs/opt/ranitax/repo*/*.pkg.tar.zst; do
    n=$(basename "$f"); n=${n%-*-*-*.pkg.tar.zst}
    if [[ -n ${en_live[$n]:-} ]]; then rm -f -- "$f" "$f.sig"; fi
done
msg "Repositorio del live: $(find "$P/airootfs/opt/ranitax" -name '*.pkg.tar.zst' | wc -l) paquetes no instalados (de $(find "$REPO" -name '*.pkg.tar.zst' | wc -l))"

if [[ ${RANITAX_PREPARE_ONLY:-0} == 1 ]]; then
    msg "Perfil preparado: $P"
    exit 0
fi

# Los paquetes propios se recompilan con la misma versión al cambiar su carpeta: una copia vieja en la caché de
# pacman del anfitrión tiene otra suma y pacstrap la da por corrupta. Se borran para que bajen del repositorio.
sudo find /var/cache/pacman/pkg -maxdepth 1 -type f \( -name 'ranitax-*' -o -name 'ribbit-*' \) -delete
msg "Construyendo la ISO con mkarchiso (tarda)"
sudo mkarchiso -v -r -w "$WORK/work" -o "$WORK/iso" "$P"
iso=$(find "$WORK/iso" -maxdepth 1 -name "ranitaxos-*-x86_64.iso" | sort | tail -1)
[[ -f $iso ]] || die "mkarchiso no dejó ninguna ISO en $WORK/iso"

msg "Suma sha256 y firma"
# siempre en out/ del repo, sin copias en otra parte: la nueva reemplaza a la anterior del mismo tipo
# (ISO, .sha256 y .sig); las -test solo reemplazan a las -test
ISO_OUT=${RANITAX_ISO_OUT:-$PWD/out}
mkdir -p "$ISO_OUT"
if ((TEST)); then
    rm -f "$ISO_OUT"/ranitaxos-*-test-x86_64.iso*
else
    find "$ISO_OUT" -maxdepth 1 -name 'ranitaxos-*-x86_64.iso*' ! -name '*-test-*' -delete
fi
name=$(basename "$iso")
sudo mv "$iso" "$ISO_OUT/$name"
sudo chown "$USER:$USER" "$ISO_OUT/$name" 2>/dev/null || true
clean_dir "$WORK/iso"
(cd "$ISO_OUT" && sha256sum "$name" > "$name.sha256")
FPR=$(<keys/FINGERPRINT)
GNUPGHOME="$RDIR/gnupg" gpg --batch --yes --pinentry-mode loopback --passphrase-file "$RDIR/passphrase" \
    -u "$FPR" --detach-sign -o "$ISO_OUT/$name.sig" "$ISO_OUT/$name"
msg "ISO lista: $ISO_OUT/$name ($(du -h "$ISO_OUT/$name" | cut -f1))"
