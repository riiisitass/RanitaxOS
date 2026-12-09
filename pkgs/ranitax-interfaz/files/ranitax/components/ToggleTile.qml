import QtQuick
import QtQuick.Layouts
import qs.services

// Botón grande del centro de control (Wi-Fi, Bluetooth, etc.).
Rectangle {
    id: root

    property string icon
    property string title
    property string subtitle
    property bool on: false
    property bool moreVisible: false   // muestra el botón de la derecha
    signal toggled
    signal more

    implicitHeight: 58
    radius: Theme.radius
    color: on ? Theme.activeFill : area.containsMouse ? Theme.surfaceHighest : Theme.surfaceHigh

    scale: area.pressed ? 0.97 : 1
    Behavior on scale { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
    Behavior on color { ColorAnimation { duration: Theme.anim } }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: root.moreVisible ? 32 : 10
        spacing: 10

        Icon {
            text: root.icon
            size: 22
            fill: root.on ? 1 : 0
            color: root.on ? Theme.activeFg : Theme.fg
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Txt {
                Layout.fillWidth: true
                text: root.title
                font.weight: Font.DemiBold
                color: root.on ? Theme.activeFg : Theme.fg
            }
            Txt {
                Layout.fillWidth: true
                visible: text !== ""
                text: root.subtitle
                font.pixelSize: Theme.textSmall
                color: root.on ? Theme.alpha(Theme.activeFg, 0.8) : Theme.fgMuted
            }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: e => {
            if (e.button === Qt.RightButton) { Sounds.play("click"); root.more(); return; }
            Sounds.play(root.on ? "toggle-off" : "toggle-on");
            root.toggled();
        }
    }

    // Botón de la derecha (opcional): abre los detalles del tile
    IconButton {
        anchors.right: parent.right
        anchors.rightMargin: 2
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: 30; implicitHeight: 30
        visible: root.moreVisible
        icon: "chevron_right"
        iconSize: 18
        onClicked: root.more()
    }
}
