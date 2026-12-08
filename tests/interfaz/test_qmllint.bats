#!/usr/bin/env bats
# MÓDULO 6: compuerta de QML. tests/interfaz/qmllint.sh corre qmllint sobre TODOS los .qml
# de la interfaz. Aquí se comprueba que pasa limpio, que caza un binding roto a propósito,
# y —si quickshell y Wayland están— que la interfaz carga de verdad (cargar-interfaz.sh).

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

@test "con quickshell y Wayland, la interfaz carga de verdad sin errores de QML" {
    command -v qs >/dev/null || skip "quickshell no instalado: la carga real corre donde esté qs"
    [ -n "${WAYLAND_DISPLAY:-}" ] || skip "sin sesión Wayland (WSLg la trae)"
    run bash tests/interfaz/cargar-interfaz.sh 50
    echo "$output"
    [ "$status" -eq 0 ]
}
