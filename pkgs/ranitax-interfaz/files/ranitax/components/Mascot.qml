import QtQuick
import Quickshell
import qs.services

// RanitaxOS: en lugar de Quarki (la mascota de Quantum Linux), la marca del estilo.
// Conserva las propiedades de la mascota original para que quien la usa no cambie.
Item {
    id: root
    property string mood: "awake"
    property bool active: true
    property bool showZ: true
    property point look: Qt.point(0, 0)

    Image {
        anchors.fill: parent
        anchors.margins: parent.width * 0.12
        source: Theme.mark
        sourceSize: Qt.size(128, 128)
        fillMode: Image.PreserveAspectFit
        opacity: root.mood === "sleep" ? 0.7 : 1
    }
}
