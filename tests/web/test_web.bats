#!/usr/bin/env bats
# Página web (web/): estática, Liquid Glass v2, sin dependencias externas y con los recursos acordados.

setup() {
    W=web
    ASSETS="logo.svg rana.png dunas-noche.jpg escritorio.jpg menu.jpg centro.jpg estilos.jpg decoracion.jpg sesion.jpg instalador.jpg tienda.jpg"
}

check_v2_palette() {
    python3 - "$@" <<'PY'
import re, sys

PALETA_V2 = {
    "080a14", "0d0f1c", "0f1221", "141729", "181c30", "212640",
    "8b5cf6", "a78bfa", "7c3aed",
    "38bdf8", "3b82f6", "22d3ee",
    "ffffff", "eef2ff", "9ca3af",
    "b2f2d9", "10b981", "4ade80", "f59e0b", "ef4444",
}
COLOR = re.compile(
    r"#([0-9a-fA-F]{6})(?:[0-9a-fA-F]{2})?\b"
    r"|rgba?\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)"
)
ok = True
for ruta in sys.argv[1:]:
    malos = set()
    with open(ruta, encoding="utf-8") as f:
        for m in COLOR.finditer(f.read()):
            if m.group(1):
                h = m.group(1).lower()
            else:
                h = "%02x%02x%02x" % tuple(int(m.group(i)) for i in (2, 3, 4))
            if h not in PALETA_V2:
                malos.add("#" + h)
    if malos:
        ok = False
        print(ruta)
        for h in sorted(malos):
            print("  FUERA", h)
sys.exit(0 if ok else 1)
PY
}

@test "web: los colores de estilos.css son de la paleta Liquid Glass v2" {
    run check_v2_palette "$W/estilos.css"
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
        [[ $r == https://* ]] && continue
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
    ! grep -nE 'https?://' "$W"/*.css "$W"/*.js || false
    ! grep -nE 'http://|(src|poster)="https://|<link[^>]*href="https://' "$W/index.html" || false
    ! grep -nE '/mnt/[a-z]/|/home/|[A-Za-z]:\\[A-Za-z]|file://' "$W"/*.html "$W"/*.css "$W"/*.js || false
}

@test "web: un único enlace de descarga configurable" {
    [ "$(grep -o 'data-iso-url' "$W/index.html" | wc -l)" -eq 1 ]
}

@test "web: sin video y capturas JPG de 1920×1080 que pesan menos de 450 KB" {
    ! grep -nE '<video|\.mp4' "$W/index.html" "$W/app.js" || false
    local f
    for f in "$W"/assets/*.jpg; do
        [ "$(file -b --mime-type "$f")" = image/jpeg ] || { echo "no es JPG: $f"; return 1; }
        [ "$(identify -format '%wx%h' "$f")" = 1920x1080 ] || { echo "tamaño: $f"; return 1; }
        [ "$(stat -c %s "$f")" -lt 460800 ] || { echo "peso: $f"; return 1; }
    done
}

@test "web: index.html y app.js también usan solo colores de la paleta Liquid Glass v2" {
    run check_v2_palette "$W/index.html" "$W/app.js"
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

@test "web: respeta prefers-reduced-motion" {
    grep -q '@media (prefers-reduced-motion: reduce)' "$W/estilos.css"
    grep -q 'prefers-reduced-motion' "$W/app.js"
}

@test "web: el simulador tiene pausa y se detiene fuera de la vista" {
    grep -q 'id="simulador"' "$W/index.html"
    grep -qE '<button[^>]*data-sim-pausa' "$W/index.html"
    grep -q 'Recreación interactiva' "$W/index.html"
    grep -q 'IntersectionObserver' "$W/app.js"
    grep -q 'document.hidden' "$W/app.js"
}

@test "web: app.js no crea nodos" {
    ! grep -vE '^\s*(//|/?\*)' "$W/app.js" | grep -n 'createElement' || false
}

@test "web: toda <img> declara width y height" {
    local img
    while read -r img; do
        [[ $img == *' width="'* && $img == *' height="'* ]] || { echo "$img"; return 1; }
    done < <(grep -oE '<img[^>]*>' "$W/index.html")
}
