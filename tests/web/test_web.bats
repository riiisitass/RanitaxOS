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
    ! grep -nE 'https?://' "$W"/*.html "$W"/*.css "$W"/*.js || false
    ! grep -nE '/mnt/[a-z]/|/home/|[A-Za-z]:\\[A-Za-z]|file://' "$W"/*.html "$W"/*.css "$W"/*.js || false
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

@test "web: index.html y app.js también usan solo colores de la paleta (SVG inline incluido)" {
    run python3 tests/config/palette-check.py --css "$W/index.html" "$W/app.js"
    echo "$output"
    [ "$status" -eq 0 ]
}

@test "web: CSP estricta en <meta> y sin referrer" {
    local csp
    csp=$(grep -o '<meta http-equiv="Content-Security-Policy" content="[^"]*"' "$W/index.html")
    [ -n "$csp" ]
    for d in "default-src 'self'" "script-src 'self'" "style-src 'self'" "object-src 'none'" "base-uri 'self'" "form-action 'none'"; do
        [[ $csp == *"$d"* ]] || { echo "falta: $d"; return 1; }
    done
    [[ $csp != *unsafe-* && $csp != *frame-ancestors* ]]
    grep -q '<meta name="referrer" content="no-referrer"' "$W/index.html"
}

@test "web: index.html sin scripts inline, manejadores on…= ni style=" {
    ! grep -nE '<script>|<script [^>]*>[^<]+</script>' "$W/index.html" || false
    ! grep -nE '\son[a-z]+=' "$W/index.html" || false
    ! grep -nE '\sstyle=' "$W/index.html" || false
}

@test "web: app.js no inyecta HTML ni evalúa código" {
    ! grep -vE '^\s*(//|/?\*)' "$W/app.js" | grep -nE 'innerHTML|outerHTML|insertAdjacentHTML|document\.write|\beval\(|new Function|setAttribute\(["'"'"']style' || false
}

@test "web: el enlace de descarga solo se activa con https" {
    grep -q 'new URL(' "$W/app.js"
    grep -q "protocol === \"https:\"\|protocol === 'https:'" "$W/app.js"
}

@test "web: respeta prefers-reduced-motion y el video carga solo metadatos" {
    grep -q '@media (prefers-reduced-motion: reduce)' "$W/estilos.css"
    grep -q 'prefers-reduced-motion' "$W/app.js"
    grep -qE '<video[^>]*preload="metadata"' "$W/index.html"
}
