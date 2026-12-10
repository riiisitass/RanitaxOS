#!/usr/bin/env bats
# Dock y barra superior con una ventana maximizada: el globo del dock no se va antes de llegar a la «×» y la
# barra escondida no baja encima de los botones de la ventana.
# Ejecutar dentro de WSL como builder, desde la raíz del repo:  bats tests/interfaz/

setup() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    B=pkgs/ranitax-interfaz/files/ranitax/modules/bar
}

@test "dock: salir de una fila hacia su «×» no programa el cierre del globo" {
    run grep -n 'onExited: hideTimer.restart()' $B/Dock.qml
    [ "$status" -ne 0 ]
    grep -q 'id: bubbleHover' $B/Dock.qml
    grep -q 'if (bubbleHover.hovered || bridgeHover.hovered) return;' $B/Dock.qml
}

@test "dock: puente entre la barra y el globo dentro de la máscara, y la barra sigue visible sobre el globo" {
    grep -q 'Region { item: dock.popup && dock.menuGroup === null ? bridge : null }' $B/Dock.qml
    grep -q 'id: bridge' $B/Dock.qml
    grep -q 'if (on) { hideTimer.stop(); revealTimer.stop(); hovering = true; }' $B/Dock.qml
    grep -A2 'id: hideTimer' $B/Dock.qml | grep -q 'interval: 300'
}

@test "barra: la franja para asomarla deja libre la esquina de los botones y pide una pausa" {
    grep -q 'readonly property int buttonsCorner: Settings.windows.titlebars ? 240 : 0' $B/Bar.qml
    grep -q 'x: Settings.windows.buttonsLeft ? bar.buttonsCorner : 0' $B/Bar.qml
    grep -q 'width: parent.width - bar.buttonsCorner; height: 3' $B/Bar.qml
    grep -q 'Timer { id: peekDelay; interval: 280; onTriggered: bar.peeking = true }' $B/Bar.qml
}
