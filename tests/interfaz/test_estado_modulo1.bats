#!/usr/bin/env bats
# MÓDULO 1 — núcleo de estado (services/Settings.qml):
#   - cero residuo de Wayfire (el compositor es Hyprland),
#   - una sola ruta de escritura con guardia contra el auto-reload (carrera del slider),
#   - la interfaz QML no tiene errores de sintaxis (qmllint, si está disponible).

setup() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    IFZ=pkgs/ranitax-interfaz
    SETTINGS=$IFZ/files/ranitax/services/Settings.qml
    QMLLINT=/usr/lib/qt6/bin/qmllint
    [ -x "$QMLLINT" ] || QMLLINT=$(command -v qmllint || true)
}

@test "no queda ninguna referencia a Wayfire en los paquetes (compositor = Hyprland)" {
    run grep -rin wayfire pkgs/
    # grep devuelve 1 cuando no hay coincidencias: eso es lo que queremos.
    [ "$status" -ne 0 ]
    [ -z "$output" ]
}

@test "Settings.qml: toda persistencia pasa por writeSettings() (escritura única)" {
    # Solo puede existir UNA llamada cruda a file.writeAdapter(): la de dentro de writeSettings().
    [ "$(grep -c 'file.writeAdapter()' "$SETTINGS")" -eq 1 ]
    # Y ningún writeAdapter() suelto (sin 'file.') en handlers del FileView.
    run grep -nE '(^|[^.])writeAdapter\(\)' "$SETTINGS"
    [ -z "$output" ]
    grep -q 'function writeSettings' "$SETTINGS"
}

@test "Settings.qml: el onFileChanged ignora la propia escritura (evita la carrera)" {
    grep -q 'property bool _selfWrite' "$SETTINGS"
    grep -q 'if (root._selfWrite)' "$SETTINGS"
    # el temporizador que rearma la ventana de auto-escritura existe
    grep -q 'id: fileWriteGuard' "$SETTINGS"
}

@test "Settings.qml: las mutaciones no escriben antes de la primera carga (loaded)" {
    # set/setMany comprueban 'loaded' antes de tocar settings.json.
    grep -qE 'if \(!loaded \|\| adapter\[section\] === undefined\)' "$SETTINGS"
    grep -qE 'if \(!loaded \|\| !obj' "$SETTINGS"
}

@test "qmllint: la interfaz QML no tiene errores de sintaxis" {
    [ -x "$QMLLINT" ] || skip "qmllint no disponible en este entorno"
    local errores=0 out qml
    while IFS= read -r qml; do
        # Solo errores de lexer/parser; los avisos de import (Quickshell ausente) no cuentan.
        out=$("$QMLLINT" "$qml" 2>&1 | grep -E 'Expected token|Unexpected token|Syntax error|Unterminated') || true
        if [ -n "$out" ]; then echo "SINTAXIS en $qml:"; echo "$out"; errores=1; fi
    done < <(find "$IFZ/files/ranitax" -name '*.qml')
    [ "$errores" -eq 0 ]
}
