#!/usr/bin/env bash
# RanitaxOS: publica el repositorio [ranitax] (out/repo) en GitHub Releases, release «repo».
# Es de donde los sistemas instalados bajan las actualizaciones de RanitaxOS (post-install pone esa dirección en
# /etc/pacman.conf). Ejecutar en WSL, desde la raíz del repo, con «gh auth login» hecho:
#   bash scripts/publicar-repo.sh
# Sube los paquetes y firmas nuevos, reemplaza la base de datos y borra de la release los paquetes que ya no están
# en out/repo. Primero compilar con scripts/build-repo.sh (los de testing van a out/repo-testing y no se publican).
set -euo pipefail
GH_REPO=${GH_REPO:-riiisitass/RanitaxOS}
TAG=repo
DIR=${1:-out/repo}
export GH_REPO

[[ -f $DIR/ranitax.db && -f $DIR/ranitax.db.sig ]] || { echo "Falta $DIR/ranitax.db (o su firma). Compila primero." >&2; exit 1; }

if ! gh release view "$TAG" >/dev/null 2>&1; then
    gh release create "$TAG" --title "Repositorio de paquetes de RanitaxOS" \
        --notes "Paquetes firmados del repositorio [ranitax]. Los usa pacman para actualizar RanitaxOS; no hace falta descargarlos a mano." \
        --latest=false
fi

mapfile -t locales < <(cd "$DIR" && ls -1 -- *.pkg.tar.zst *.pkg.tar.zst.sig ranitax.db ranitax.db.sig ranitax.files ranitax.files.sig 2>/dev/null)
mapfile -t remotos < <(gh release view "$TAG" --json assets --jq '.assets[].name')

nuevos=()
for f in "${locales[@]}"; do
    case $f in
        ranitax.db | ranitax.db.sig | ranitax.files | ranitax.files.sig) ;;   # siempre: cambian en cada publicación
        *) printf '%s\n' "${remotos[@]}" | grep -qxF -- "$f" && continue ;;
    esac
    nuevos+=("$DIR/$f")
done
# Primero los paquetes y al final la base de datos: así nunca anuncia un paquete que todavía no se subió.
paquetes=() base=()
for f in "${nuevos[@]}"; do
    case $f in */ranitax.db* | */ranitax.files*) base+=("$f") ;; *) paquetes+=("$f") ;; esac
done
((${#paquetes[@]} == 0)) || gh release upload "$TAG" "${paquetes[@]}" --clobber
gh release upload "$TAG" "${base[@]}" --clobber

for r in "${remotos[@]}"; do
    printf '%s\n' "${locales[@]}" | grep -qxF -- "$r" || gh release delete-asset "$TAG" "$r" --yes
done
echo "Publicado: ${#paquetes[@]} archivos de paquetes nuevos y la base de datos en $GH_REPO (release $TAG)."
