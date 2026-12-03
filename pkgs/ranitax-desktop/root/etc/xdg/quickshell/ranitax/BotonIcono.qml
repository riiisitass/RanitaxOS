// Botón redondo con un ícono: se ilumina al pasar el ratón y se encoge un poco al pulsarlo.
import QtQuick

Rectangle {
    id: boton

    property string icono
    property real tam: 18
    property color colorIcono: Tema.texto
    property bool activo: false
    property string ayuda: ""
    readonly property bool encima: zona.containsMouse

    signal clic
    signal clicDerecho

    implicitWidth: 36
    implicitHeight: 36
    radius: height / 2
    color: activo ? Tema.verde : (zona.containsMouse ? Tema.resalte : "transparent")
    scale: zona.pressed ? 0.9 : 1

    Behavior on color { ColorAnimation { duration: Tema.anim } }
    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

    Icono {
        anchors.centerIn: parent
        text: boton.icono
        tam: boton.tam
        color: boton.activo ? Tema.fondo : boton.colorIcono
    }

    MouseArea {
        id: zona
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: m => m.button === Qt.RightButton ? boton.clicDerecho() : boton.clic()
    }
}
