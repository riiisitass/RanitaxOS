// Una "isla" de la barra: cápsula de vidrio que se ajusta a lo que lleva dentro.
import QtQuick
import QtQuick.Layouts

Rectangle {
    default property alias contenido: fila.data
    property alias espacio: fila.spacing
    property int relleno: 8

    implicitHeight: 42
    implicitWidth: fila.implicitWidth + relleno * 2
    radius: height / 2
    color: Tema.vidrio
    border.width: 1
    border.color: Tema.borde

    Behavior on implicitWidth { NumberAnimation { duration: Tema.anim; easing.type: Easing.OutCubic } }

    RowLayout {
        id: fila
        anchors.centerIn: parent
        spacing: 4
    }
}
