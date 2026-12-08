#!/usr/bin/env bats
# Lista curada de la Tienda (pkgs/ribbit/lib/tienda-curada.tsv): contrato del TSV, colecciones coherentes y
# que no se ofrezca nada que no exista. Ejecutar en WSL:  bats tests/ribbit/

setup() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    C=pkgs/ribbit/lib/tienda-curada.tsv
}

@test "curada: cada fila respeta su contrato de columnas" {
    run awk -F'\t' '
        /^#/ || NF == 0 { next }
        $1 == "repo"      && NF != 7 { print "repo con " NF " columnas: " $2; bad = 1 }
        $1 == "flatpak"   && (NF < 2 || NF > 3) { print "flatpak con " NF " columnas: " $2; bad = 1 }
        $1 == "coleccion" && NF != 4 { print "coleccion con " NF " columnas: " $2; bad = 1 }
        $1 == "ocultar"   && NF != 2 { print "ocultar con " NF " columnas: " $2; bad = 1 }
        $1 !~ /^(repo|flatpak|coleccion|ocultar)$/ { print "origen desconocido: " $1; bad = 1 }
        $1 == "repo" && $4 !~ /^(juegos|internet|multimedia|trabajo|sistema)$/ { print "categoría rara: " $2 " " $4; bad = 1 }
        $1 == "repo" && $3 !~ /^[01]$/ { print "destacada no es 0/1: " $2; bad = 1 }
        END { exit bad }' "$C"
    echo "$output"
    [ "$status" -eq 0 ]
}

@test "curada: sin ids repetidos por origen" {
    run bash -c "grep -v '^#' '$C' | awk -F'\t' 'NF { print \$1 \"\t\" \$2 }' | sort | uniq -d"
    [ -z "$output" ]
}

@test "curada: cada app de una colección está en la lista curada (repo o flatpak)" {
    run python3 - "$C" <<'PY'
import sys
filas = [l.rstrip("\n").split("\t") for l in open(sys.argv[1], encoding="utf-8") if l.strip() and not l.startswith("#")]
ofrecidas = {f[1] for f in filas if f[0] in ("repo", "flatpak")}
mal = [(f[1], i) for f in filas if f[0] == "coleccion" for i in f[3].split(",") if i not in ofrecidas]
for clave, i in mal:
    print(f"{clave}: {i} no está en la lista curada")
sys.exit(1 if mal else 0)
PY
    echo "$output"
    [ "$status" -eq 0 ]
}

@test "curada: colecciones pedidas para la v1.1 (estudiar, streaming, dev kit, creadores)" {
    for c in estudiar streaming devkit creadores navegadores comunicacion retro; do
        grep -qP "^coleccion\t$c\t" "$C"
    done
    # al menos 60 apps del repositorio y 20 de Flathub
    [ "$(grep -c $'^repo\t' "$C")" -ge 60 ]
    [ "$(grep -c $'^flatpak\t' "$C")" -ge 20 ]
}

@test "curada: cada paquete «repo» existe en los repositorios (pacman -Si)" {
    command -v pacman >/dev/null || skip "sin pacman"
    LC_ALL=C pacman -Si pacman >/dev/null 2>&1 || skip "sin bases de pacman sincronizadas"
    run bash scripts/verificar-tienda.sh --sin-red
    echo "$output"
    [ "$status" -eq 0 ]
}

@test "curada: timeshift no se ofrece (RanitaxOS usa Snapper para volver atrás)" {
    ! grep -qP "^repo\ttimeshift\t" "$C" || false
}

@test "tienda: la búsqueda usa claves precalculadas y no distingue tildes" {
    s=pkgs/ranitax-interfaz/files/ranitax/modules/store/StoreWindow.qml
    grep -q '_q: win.fold(nombre' "$s"
    grep -q 'const hay = a._q;' "$s"
    grep -q 'normalize("NFD")' "$s"
}
