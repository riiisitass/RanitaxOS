#!/usr/bin/env bats
# scripts/check-hyprbars.sh: ranitax-hyprbars compilado contra el Hyprland que hoy trae Arch.

setup() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    REPO=$BATS_TEST_TMPDIR/repo
    mkdir -p "$REPO" "$BATS_TEST_TMPDIR/pkg"
    cat > "$BATS_TEST_TMPDIR/pkg/.BUILDINFO" <<'EOF'
format = 2
pkgname = ranitax-hyprbars
installed = aquamarine-0.16.0-1-x86_64
installed = hyprgraphics-0.8.0-1-x86_64
installed = hyprland-0.57.2-3-x86_64
installed = hyprland-qtutils-0.1.4-1-x86_64
installed = hyprutils-0.14.4-1-x86_64
EOF
    (cd "$BATS_TEST_TMPDIR/pkg" && bsdtar --zstd -cf "$REPO/ranitax-hyprbars-0.57.2-2-x86_64.pkg.tar.zst" .BUILDINFO)
}

@test "check-hyprbars: mismas versiones sale 0" {
    HYPRBARS_ACTUAL=$'hyprland 0.57.2-3\naquamarine 0.16.0-1\nhyprgraphics 0.8.0-1\nhyprutils 0.14.4-1' \
        run bash scripts/check-hyprbars.sh "$REPO"
    echo "$output"
    [ "$status" -eq 0 ]
}

@test "check-hyprbars: Arch recompiló hyprland (mismo pkgver) sale 1 y lo explica" {
    HYPRBARS_ACTUAL=$'hyprland 0.57.2-4\naquamarine 0.16.0-1\nhyprgraphics 0.8.0-1\nhyprutils 0.14.4-1' \
        run bash scripts/check-hyprbars.sh "$REPO"
    echo "$output"
    [ "$status" -eq 1 ]
    [[ $output == *"hyprland: compilado con 0.57.2-3, Arch trae 0.57.2-4"* ]]
    [[ $output == *"sube pkgrel"* ]]
}

@test "check-hyprbars: cambia una biblioteca (hyprgraphics) sale 1" {
    HYPRBARS_ACTUAL=$'hyprland 0.57.2-3\naquamarine 0.16.0-1\nhyprgraphics 0.9.0-1\nhyprutils 0.14.4-1' \
        run bash scripts/check-hyprbars.sh "$REPO"
    [ "$status" -eq 1 ]
    [[ $output == *"hyprgraphics: compilado con 0.8.0-1, Arch trae 0.9.0-1"* ]]
}

@test "check-hyprbars: no confunde hyprland con hyprland-qtutils y usa el paquete más nuevo" {
    (cd "$BATS_TEST_TMPDIR/pkg" && sed -i 's/hyprland-0.57.2-3/hyprland-0.57.2-1/' .BUILDINFO &&
        bsdtar --zstd -cf "$REPO/ranitax-hyprbars-0.57.2-1-x86_64.pkg.tar.zst" .BUILDINFO)
    HYPRBARS_ACTUAL=$'hyprland 0.57.2-3\nhyprland-qtutils 9.9.9-9' run bash scripts/check-hyprbars.sh "$REPO"
    echo "$output"
    [ "$status" -eq 0 ]
}

@test "check-hyprbars: sin el paquete sale 2" {
    rm -f "$REPO"/*.pkg.tar.zst
    HYPRBARS_ACTUAL='hyprland 0.57.2-3' run bash scripts/check-hyprbars.sh "$REPO"
    [ "$status" -eq 2 ]
}

@test "build-repo.sh no copia a out/ con ranitax-hyprbars desfasado" {
    grep -q 'bash scripts/check-hyprbars.sh "$REPO" || die' scripts/build-repo.sh
    [ "$(grep -n 'bash scripts/check-hyprbars.sh' scripts/build-repo.sh | head -1 | cut -d: -f1)" -lt "$(grep -n 'rm -rf out/repo &&' scripts/build-repo.sh | head -1 | cut -d: -f1)" ]
}
