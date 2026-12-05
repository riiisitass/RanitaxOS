import QtQuick
import qs.services
import qs.components

// Ícono para apps de Ranitax Store: admite rutas absolutas a PNG (AppStream local de Flathub)
// o nombres de tema (WhiteSur/hicolor del repo), con respaldo de Material Symbols.
Item {
    id: root

    property string iconSource: ""
    property int size: 44

    readonly property bool isFile: iconSource.startsWith("/")

    implicitWidth: size
    implicitHeight: size

    Image {
        id: fileImg
        anchors.fill: parent
        visible: root.isFile && status === Image.Ready
        source: root.isFile ? "file://" + root.iconSource : ""
        asynchronous: true
        cache: false
        sourceSize: Qt.size(root.size, root.size)
        fillMode: Image.PreserveAspectFit
    }

    AppIcon {
        id: themeImg
        anchors.fill: parent
        visible: !root.isFile && root.iconSource !== ""
        name: !root.isFile ? root.iconSource : ""
        size: root.size
    }

    Icon {
        anchors.centerIn: parent
        visible: !fileImg.visible && !themeImg.visible
        text: "apps"
        size: Math.round(root.size * 0.68)
        color: Theme.fgMuted
    }
}
