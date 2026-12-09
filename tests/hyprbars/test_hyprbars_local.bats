#!/usr/bin/env bats
# ranitax-hyprbars-local: recompila hyprbars en el equipo cuando Arch actualizó hyprland antes que ranitax-hyprbars.
# hyprctl, curl, make y ranitax-tema son simulados; tar es el real.

setup() {
    S="$BATS_TEST_DIRNAME/../../pkgs/ranitax-hyprbars/ranitax-hyprbars-local"
    B=$BATS_TEST_TMPDIR/bin
    CALLS=$BATS_TEST_TMPDIR/calls
    export HOME=$BATS_TEST_TMPDIR/home XDG_DATA_HOME=$BATS_TEST_TMPDIR/home/.local/share
    D=$XDG_DATA_HOME/ranitax/hyprbars
    mkdir -p "$B" "$HOME"
    HYPR=1111111111111111111111111111111111111111
    PIN_TOML=2222222222222222222222222222222222222222
    PIN_PKG=3333333333333333333333333333333333333333
    echo "$PIN_PKG" > "$BATS_TEST_TMPDIR/commit"
    export RANITAX_HYPRBARS_COMMIT=$BATS_TEST_TMPDIR/commit
    export RANITAX_HYPRBARS_PINS=https://pins.test/hyprpm.toml RANITAX_HYPRBARS_SRC=https://src.test/archive
    export RANITAX_HYPRBARS_PATCH=$BATS_TEST_TMPDIR/no-hay.patch

    # código fuente falso: hyprland-plugins-<commit>/hyprbars/
    mkdir -p "$BATS_TEST_TMPDIR/src/hyprland-plugins-x/hyprbars"
    tar -czf "$BATS_TEST_TMPDIR/src.tar.gz" -C "$BATS_TEST_TMPDIR/src" hyprland-plugins-x

    cat > "$B/hyprctl" <<EOF
#!/bin/sh
echo "hyprctl \$*" >> "$CALLS"
echo '{"version": "0.58.0", "commit": "$HYPR"}'
EOF
    cat > "$B/curl" <<EOF
#!/bin/sh
for a; do u=\$a; done
echo "curl \$u" >> "$CALLS"
case \$u in
    *.toml) printf '[repository]\ncommit_pins = [\n    ["$HYPR", "$PIN_TOML"], # 0.58.0\n]\n' ;;
    *.tar.gz) [ -n "\${CURL_FAIL_SRC:-}" ] && exit 22; cat "$BATS_TEST_TMPDIR/src.tar.gz" ;;
esac
EOF
    cat > "$B/make" <<EOF
#!/bin/sh
echo "make \$*" >> "$CALLS"
[ -f "\$2/parcheado" ] && echo "make con el parche" >> "$CALLS"
[ -n "\${MAKE_FAIL:-}" ] && exit 2
echo so > "\$2/hyprbars.so"
EOF
    cat > "$B/ranitax-tema" <<EOF
#!/bin/sh
echo "ranitax-tema \$*" >> "$CALLS"
EOF
    chmod +x "$B"/*
    export PATH=$B:$PATH
    : > "$CALLS"
}

@test "compila con el commit de hyprpm.toml para este Hyprland, lo guarda y vuelve a aplicar el tema" {
    mkdir -p "$D/viejo0000000000/" && touch "$D/viejo0000000000/hyprbars.so" "$D/viejo0000000000.fallo"
    run bash "$S" abcdef0123456789
    echo "$output"; cat "$CALLS"
    [ "$status" -eq 0 ]
    [ -f "$D/abcdef0123456789/hyprbars.so" ]
    grep -qx "curl https://src.test/archive/$PIN_TOML.tar.gz" "$CALLS"
    grep -q "^make -C .*/hyprbars all" "$CALLS"
    grep -qx "ranitax-tema apply" "$CALLS"
    [ ! -e "$D/viejo0000000000" ]
    [ ! -e "$D/viejo0000000000.fallo" ]
}

@test "si hyprpm.toml no conoce este Hyprland usa el commit del paquete" {
    HYPR_OTRO=4444444444444444444444444444444444444444
    sed -i "s/$HYPR/$HYPR_OTRO/" "$B/hyprctl"
    run bash "$S" abcdef0123456789
    [ "$status" -eq 0 ]
    grep -qx "curl https://src.test/archive/$PIN_PKG.tar.gz" "$CALLS"
}

@test "si ya está compilado no descarga ni compila nada" {
    mkdir -p "$D/abcdef0123456789" && touch "$D/abcdef0123456789/hyprbars.so"
    run bash "$S" abcdef0123456789
    [ "$status" -eq 0 ]
    [ ! -s "$CALLS" ]
}

@test "si no compila deja la marca de fallo, no guarda nada y no recarga el tema" {
    MAKE_FAIL=1 run bash "$S" abcdef0123456789
    echo "$output"
    [ "$status" -eq 1 ]
    [ -f "$D/abcdef0123456789.fallo" ]
    [ ! -e "$D/abcdef0123456789" ]
    ! grep -q "ranitax-tema" "$CALLS" || false
}

@test "si no se puede descargar el código deja la marca de fallo" {
    CURL_FAIL_SRC=1 run bash "$S" abcdef0123456789
    [ "$status" -eq 1 ]
    [ -f "$D/abcdef0123456789.fallo" ]
}

@test "rechaza una huella que no es hexadecimal (no sale de su carpeta)" {
    run bash "$S" '../../x'
    [ "$status" -eq 2 ]
    [ ! -s "$CALLS" ]
}

@test "el paquete instala el script, guarda la huella del Hyprland y depende de las herramientas para compilar" {
    P="$BATS_TEST_DIRNAME/../../pkgs/ranitax-hyprbars/PKGBUILD"
    grep -qF 'install -Dm755 "$startdir/ranitax-hyprbars-local" "$pkgdir/usr/bin/ranitax-hyprbars-local"' "$P"
    grep -qF 'pacman -Q hyprland aquamarine hyprgraphics hyprutils hyprlang hyprcursor > "$pkgdir/usr/share/ranitax/hyprbars-build"' "$P"
    grep -qF 'echo "$_commit" > "$pkgdir/usr/share/ranitax/hyprbars-commit"' "$P"
    grep -qF "depends=('hyprland' 'gcc' 'make' 'patch' 'pkgconf' 'curl' 'python')" "$P"
}

@test "el paquete aplica minimizar.patch (con su suma) y lo deja para la recompilación local" {
    P="$BATS_TEST_DIRNAME/../../pkgs/ranitax-hyprbars/PKGBUILD"
    M="$BATS_TEST_DIRNAME/../../pkgs/ranitax-hyprbars/minimizar.patch"
    grep -qF 'patch -Np1 -i "$srcdir/minimizar.patch"' "$P"
    grep -qF "'$(sha256sum "$M" | cut -d' ' -f1)'" "$P"
    grep -qF 'install -Dm644 "$srcdir/minimizar.patch" "$pkgdir/usr/share/ranitax/hyprbars-minimizar.patch"' "$P"
    # reenvía el pedido de minimizar de la app (xdg_toplevel / X11) como window.minimize
    grep -qF 'm_events.stateRequest.listen' "$M"
    grep -qF 'Event::bus()->m_events.window.minimize.emit(WINDOW, true);' "$M"
}

@test "recompilación local: aplica el parche de minimizar" {
    printf -- '--- /dev/null\n+++ b/hyprbars/parcheado\n@@ -0,0 +1 @@\n+si\n' > "$BATS_TEST_TMPDIR/ok.patch"
    RANITAX_HYPRBARS_PATCH=$BATS_TEST_TMPDIR/ok.patch run bash "$S" abcdef0123456789
    echo "$output"
    [ "$status" -eq 0 ]
    grep -qx "make con el parche" "$CALLS"
}

@test "recompilación local: si el parche ya no aplica, compila sin él" {
    printf -- '--- a/hyprbars/barDeco.cpp\n+++ b/hyprbars/barDeco.cpp\n@@ -1 +1 @@\n-no existe\n+tampoco\n' > "$BATS_TEST_TMPDIR/malo.patch"
    RANITAX_HYPRBARS_PATCH=$BATS_TEST_TMPDIR/malo.patch run bash "$S" abcdef0123456789
    echo "$output"
    [ "$status" -eq 0 ]
    [[ $output == *"se compila sin él"* ]]
    [ "$(grep -c '^curl https://src.test' "$CALLS")" -eq 2 ]
    ! grep -qx "make con el parche" "$CALLS" || false
    [ -f "$D/abcdef0123456789/hyprbars.so" ]
}
