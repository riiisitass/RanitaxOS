#!/usr/bin/env bats
# MÓDULO 6: compuerta de QML. tests/interfaz/qmllint.sh corre qmllint sobre TODOS los .qml
# de la interfaz. Aquí se comprueba que pasa limpio, que caza un binding roto a propósito,
# y —si quickshell está instalado— que el modo estricto resuelve tipos sin avisos.

setup() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    SH=tests/interfaz/qmllint.sh
    command -v qmllint >/dev/null || [ -x /usr/lib/qt6/bin/qmllint ] || skip "qmllint no instalado (qt6-declarative)"
}

@test "qmllint.sh existe y es ejecutable" {
    [ -x "$SH" ]
}

@test "qmllint pasa sobre toda la interfaz (sin errores de sintaxis)" {
    run bash "$SH"
    echo "$output"
    [ "$status" -eq 0 ]
    [[ $output == *"OK: sin errores."* ]]
}

@test "qmllint caza un binding roto introducido a propósito" {
    tmp="$BATS_TEST_TMPDIR/qml"
    mkdir -p "$tmp"
    # Un .qml válido salvo por un token inesperado (llave/paréntesis sobrante).
    cat > "$tmp/Roto.qml" <<'QML'
import QtQuick
Item {
    width: 10 )
    height: 10
}
QML
    run env RANITAX_QML_ROOT="$tmp" bash "$SH"
    echo "$output"
    [ "$status" -ne 0 ]
    [[ $output == *"SINTAXIS"* ]]
    [[ $output == *"FALLA"* ]]
}

@test "qmllint no marca como roto un .qml válido equivalente (control positivo)" {
    tmp="$BATS_TEST_TMPDIR/qml2"
    mkdir -p "$tmp"
    cat > "$tmp/Bien.qml" <<'QML'
import QtQuick
Item {
    width: 10
    height: 10
}
QML
    run env RANITAX_QML_ROOT="$tmp" bash "$SH"
    echo "$output"
    [ "$status" -eq 0 ]
}

@test "con quickshell instalado, el modo estricto resuelve tipos sin avisos" {
    [ -d /usr/lib/qt6/qml/Quickshell ] || [ -d /usr/lib/x86_64-linux-gnu/qt6/qml/Quickshell ] \
        || skip "quickshell no instalado: el chequeo estricto de tipos corre en el builder"
    run env QMLLINT_STRICT=1 bash "$SH"
    echo "$output"
    [ "$status" -eq 0 ]
}
