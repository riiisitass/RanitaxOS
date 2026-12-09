import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.services

// Ícono de app con respaldo: si el tema no tiene el ícono, usa el genérico,
// y si tampoco existe, un ícono de Material Symbols (nunca el cuadro magenta).
Item {
    id: root

    property string name: ""
    property int size: 24

    // Archivos (Thunar) lleva la carpeta en el dock, el menú y la barra de tareas: en WhiteSur su ícono es una cara
    readonly property var aliases: ({ "org.xfce.thunar": "folder", "thunar": "folder", "Thunar": "folder" })
    readonly property string iconName: aliases[root.name] ?? root.name
    // los temas dibujan la carpeta de 16–24 px como contorno de panel (blanca en el dock): se pide siempre la de
    // 64 px, la carpeta verde del menú, y se achica
    readonly property bool bigArt: root.iconName === "folder"

    readonly property string path: {
        const own = root.iconName ? Quickshell.iconPath(root.iconName, true) : "";
        if (own) return own;
        const resolved = root.iconName ? Apps.iconPathFor(root.iconName) : "";
        return resolved || Quickshell.iconPath("application-x-executable", true);
    }

    implicitWidth: size
    implicitHeight: size

    IconImage {
        id: img
        anchors.fill: parent
        implicitSize: root.size
        source: root.bigArt ? "" : root.path
        visible: !root.bigArt && root.path !== "" && status !== Image.Error
    }
    Image {
        id: big
        anchors.fill: parent
        source: root.bigArt ? root.path : ""
        sourceSize: Qt.size(64, 64)
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        smooth: true
        mipmap: true
        visible: root.bigArt && root.path !== "" && status !== Image.Error
    }
    Icon {
        anchors.centerIn: parent
        visible: !img.visible && !big.visible
        text: "apps"
        size: root.size
        color: Theme.fgMuted
    }
}
