#!/usr/bin/env bats
# Task 2b: paquetes de AUR vendorizados en [ranitax].
# Ejecutar dentro de WSL como builder, desde la raíz del repo, después de scripts/build-repo.sh:
#   bats tests/repo/test_aur.bats

# Los que el diseño y docs/hechos-verificados.md mandan vendorizar (solo AUR o fuera del alcance de [cachyos]).
EXPECTED=(supergfxctl calamares proton-ge-custom-bin papirus-folders bibata-cursor-theme-bin
          tokyonight-gtk-theme-git heroic-games-launcher-bin paru
          quickshell whitesur-icon-theme)

setup() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
}

@test "están vendorizados exactamente los paquetes esperados" {
    run bash -c 'ls -1 pkgs/aur | grep -v "^VENDORED.md$" | sort'
    [ "$output" = "$(printf '%s\n' "${EXPECTED[@]}" | sort)" ]
}

@test "check-pkgs.sh --build sale 0" {
    run bash scripts/check-pkgs.sh --build
    echo "$output" | grep -v '^OK'
    [ "$status" -eq 0 ]
}

@test "ningún PKGBUILD no -git tiene SKIP en sus sumas" {
    for d in pkgs/aur/*/; do
        n=$(basename "$d")
        [[ $n == *-git ]] && continue
        if grep -Eq "sums(_[a-z0-9_]+)?=.*SKIP" "$d/PKGBUILD"; then
            echo "SKIP en $n"; return 1
        fi
    done
}

@test "los -git están fijados a un commit" {
    for d in pkgs/aur/*-git/; do
        grep -Eq '#commit=[0-9a-f]{40}' "$d/PKGBUILD" || { echo "sin commit fijo: $d"; return 1; }
    done
}

@test "ningún archivo vendorizado añade reglas NOPASSWD" {
    # VENDORED.md lo menciona al explicar qué no se copió; se revisan solo los archivos de los paquetes.
    run grep -rl --exclude=VENDORED.md NOPASSWD pkgs/aur
    [ "$status" -ne 0 ]
}

@test "cada carpeta de pkgs/aur tiene su entrada en VENDORED.md" {
    for d in pkgs/aur/*/; do
        n=$(basename "$d")
        grep -q "^## $n\$" pkgs/aur/VENDORED.md || { echo "falta $n"; return 1; }
    done
}

@test "pacman -Sl ranitax lista todos los vendorizados" {
    tmp=$(mktemp -d)
    sudo pacman --config scripts/chroot-pacman.conf --dbpath "$tmp" -Sy >/dev/null
    run sudo pacman --config scripts/chroot-pacman.conf --dbpath "$tmp" -Sl ranitax
    sudo rm -rf "$tmp"
    for n in "${EXPECTED[@]}"; do
        grep -q "^ranitax $n " <<<"$output" || { echo "falta en [ranitax]: $n"; return 1; }
    done
}
