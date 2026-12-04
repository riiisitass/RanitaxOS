#!/usr/bin/env bats
# Página web (web/): estática, sin dependencias externas y con los recursos acordados.

setup() {
    W=web
    ASSETS="logo.svg animaciones.mp4 animaciones-poster.jpg escritorio.jpg menu.jpg lanzador.jpg salud.jpg sesion.jpg bienvenida.jpg instalador.jpg"
}

@test "web: los colores de estilos.css son de la paleta" {
    run python3 tests/config/palette-check.py --css "$W/estilos.css"
    echo "$output"
    [ "$status" -eq 0 ]
}

@test "web: assets/ tiene exactamente los recursos acordados" {
    local esperado actual
    esperado=$(tr ' ' '\n' <<<"$ASSETS" | sort)
    actual=$(ls "$W/assets" | sort)
    [ "$actual" = "$esperado" ] || { diff <(echo "$esperado") <(echo "$actual"); return 1; }
}

@test "web: todo recurso local que enlaza index.html existe" {
    local r
    while read -r r; do
        [ -f "$W/$r" ] || { echo "falta $r"; return 1; }
    done < <(grep -oE '(src|href|poster)="[^"#][^"]*"' "$W/index.html" | sed -E 's/^[a-z]+="//; s/"$//')
}

@test "web: index.html usa cada recurso de assets/" {
    local a
    for a in $ASSETS; do
        grep -q "assets/$a\"" "$W/index.html" || { echo "sin usar: $a"; return 1; }
    done
}

@test "web: sin recursos externos ni rutas locales" {
    ! grep -nE 'https?://' "$W"/*.html "$W"/*.css "$W"/*.js
    ! grep -nE '/mnt/[a-z]/|/home/|[A-Za-z]:\\\\|file://' "$W"/*.html "$W"/*.css "$W"/*.js
}

@test "web: un único enlace de descarga configurable" {
    [ "$(grep -o 'data-iso-url' "$W/index.html" | wc -l)" -eq 1 ]
}

@test "web: el video pesa menos de 8 MB y las capturas son JPG" {
    [ "$(stat -c %s "$W/assets/animaciones.mp4")" -lt 8388608 ]
    local f
    for f in "$W"/assets/*.jpg; do
        [ "$(file -b --mime-type "$f")" = image/jpeg ] || { echo "$f"; return 1; }
    done
}
