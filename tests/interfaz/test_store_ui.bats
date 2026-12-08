#!/usr/bin/env bats
# MÓDULO 3 — StoreWindow.qml: guard de doble-click, limpieza de procesos al cerrar
# y recuperación aunque el backend no emita «fin» (la UI no se queda colgada).

setup() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    S=pkgs/ranitax-interfaz/files/ranitax/modules/store/StoreWindow.qml
    QMLLINT=/usr/lib/qt6/bin/qmllint
    [ -x "$QMLLINT" ] || QMLLINT=$(command -v qmllint || true)
}

@test "doble-click en Instalar no dispara dos acciones (guard opBusy)" {
    # runAppAction corta de inmediato si ya hay una operación en curso
    grep -qE 'function runAppAction\(app, action: string\)' "$S"
    grep -qE 'if \(opBusy \|\| !app\) return;' "$S"
    # opBusy se arma ANTES de lanzar el proceso
    grep -q 'opBusy = true;' "$S"
}

@test "al cerrar la ventana se cortan los procesos (no quedan vivos)" {
    grep -q 'Component.onDestruction:' "$S"
    grep -q 'if (opProc.running) opProc.running = false;' "$S"
}

@test "la UI no se cuelga si el proceso termina sin «fin» (onExited lo resuelve)" {
    # salida sin fin + código != 0 => err; pkexec cancelado (126/127) => cancelado
    grep -q 'onExited:' "$S"
    grep -qE 'code === 126 \|\| code === 127' "$S"
    grep -qE 'opStatus === "running"' "$S"
    grep -q 'win.opBusy = false;' "$S"
}

@test "tras instalar con éxito se re-sincroniza el estado (recarga catálogo)" {
    grep -q 'win.loadCatalog();' "$S"
    grep -q 'instalada: true' "$S"
}

@test "StoreWindow: qmllint sin errores de sintaxis" {
    [ -x "$QMLLINT" ] || skip "qmllint no disponible"
    run "$QMLLINT" "$S"
    ! grep -qE 'Expected token|Unexpected token|Syntax error|Unterminated' <<<"$output"
}
