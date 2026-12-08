#!/usr/bin/env bats
# RanitaxOS v1.1 — Fase A: barra superior en píldoras continuas, reloj al centro y reproductor de la isla.
# Ejecutar dentro de WSL como builder, desde la raíz del repo:  bats tests/interfaz/

setup() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    Q=pkgs/ranitax-interfaz/files/ranitax
}

@test "barra: la izquierda es una sola píldora (BarGroup) con tramos y separadores finos" {
    b=$Q/modules/bar/Bar.qml
    [ -f "$Q/components/BarGroup.qml" ]
    [ -f "$Q/components/BarSegment.qml" ]
    [ -f "$Q/components/BarDivider.qml" ]
    grep -q 'id: leftGroup' "$b"
    [ "$(grep -c 'BarDivider { visible:' "$b")" -eq 2 ]
    # ya no hay tarjetas sueltas en la izquierda
    ! grep -q 'component Section: Card' "$b" || false
}

@test "barra: los tramos se hunden al pulsar con el resorte común (Theme.springBezier)" {
    s=$Q/components/BarSegment.qml
    grep -q 'scale: seg.pressed ? 0.92 : 1' "$s"
    grep -q 'easing.bezierCurve: Theme.springBezier' "$s"
    # tramos de al menos 36 px de alto (área clicable de la guía)
    grep -q 'implicitHeight: Theme.barPillHeight - 4' "$s"
    grep -q 'readonly property int barPillHeight: 40 + Math.max(0, Math.round(barDensityPad / 2))' "$Q/services/Theme.qml"
}

@test "barra: radio de las píldoras según las esquinas elegidas, sin números sueltos" {
    grep -q 'readonly property int barRadius: corners === "sharp" ? 8 : (corners === "round" ? 20 : 14)' "$Q/services/Theme.qml"
    ! grep -q 'radius: 13' "$Q/modules/bar/Bar.qml" || false
    ! grep -q 'radius: 13' "$Q/modules/bar/SystemArea.qml" || false
    ! grep -q 'radius: 13' "$Q/modules/bar/Status.qml" || false
}

@test "reloj central: hora y fecha en una píldora; el calendario baja centrado bajo él" {
    c=$Q/modules/bar/CenterClock.qml
    grep -q 'BarGroup {' "$c"
    grep -q 'Shell.calendarAnchor === "center"' "$c"
    grep -q 'property string calendarAnchor: "right"' "$Q/services/Shell.qml"
    grep -q 'readonly property bool centered: Shell.calendarAnchor === "center" && !fromBottom' "$Q/modules/bar/CalendarPopup.qml"
    grep -q 'x: win.centered ? Math.round((parent.width - width) / 2) : parent.width - width - 10' "$Q/modules/bar/CalendarPopup.qml"
}

@test "isla: en reposo muestra la hora con la fecha y su ancho se ajusta al texto" {
    i=$Q/modules/island/Island.qml
    grep -q 'Qt.size(Math.max(118, idleRow.implicitWidth + 32), 36)' "$i"
    grep -q 'text: clock.date.toLocaleDateString(Theme.locale, "ddd d MMM")' "$i"
}

@test "isla: fondo oscuro también en el modo claro (texto claro legible)" {
    grep -q 'color: Atomic.on ? "transparent" : (Theme.dark ? Theme.surface : Theme.fg)' "$Q/modules/island/Island.qml"
}

@test "derecha: una píldora con estado, notificaciones y apagado; los avisos van aparte" {
    a=$Q/modules/bar/SystemArea.qml
    grep -q 'component Alert: Rectangle' "$a"
    grep -q 'property string clockMode: showClock ? "full" : "none"' "$a"
    grep -q 'Status {}' "$a"
    grep -q 'onClicked: Shell.toggleSession()' "$a"
    # Status es un tramo: clic, clic derecho (Wi-Fi) y rueda (volumen)
    grep -q '^BarSegment {' "$Q/modules/bar/Status.qml"
    grep -q 'Shell.openWifi() : Shell.toggleControlCenter()' "$Q/modules/bar/Status.qml"
}

@test "música: barra de progreso que se arrastra, tiempos y barras quietas en pausa" {
    i=$Q/modules/island/Island.qml
    grep -q 'onReleased: e => { Media.seekFraction(fracAt(e.x)); scrub.dragFrac = -1; }' "$i"
    grep -q 'function fmtTime(sec: real): string' "$i"
    grep -q 'running: win.visible && (win.player?.isPlaying ?? false)' "$i"
    # controles de al menos 36 px
    grep -q 'implicitWidth: modelData.big ? 44 : 36' "$i"
}

@test "Media: un solo onPlayerChanged (dos en el mismo objeto impedían cargar el servicio)" {
    [ "$(grep -c 'onPlayerChanged' "$Q/services/Media.qml")" -eq 1 ]
}

@test "ningún .qml de la interfaz repite un manejador de señal en el mismo objeto" {
    run python3 tests/interfaz/manejadores-duplicados.py "$Q"
    echo "$output"
    [ "$status" -eq 0 ]
}
