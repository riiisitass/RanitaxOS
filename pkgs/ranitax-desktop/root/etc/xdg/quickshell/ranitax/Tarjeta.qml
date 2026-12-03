// Tarjeta de vidrio de los paneles. Se traga los clics para que un clic dentro no cierre el panel.
import QtQuick

Rectangle {
    radius: Tema.radio
    color: Tema.vidrioFuerte
    border.width: 1
    border.color: Tema.borde

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
    }
}
