import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// Fila: título y ayuda a la izquierda, el control a la derecha.
RowLayout {
    id: root

    property string title: ""
    property string help: ""
    property string icon: ""
    property bool advanced: false
    default property alias control: holder.data

    visible: !advanced || Settings.ui.advanced
    opacity: enabled ? 1 : 0.45
    Layout.fillWidth: true
    spacing: 16

    Rectangle {
        visible: root.icon !== ""
        implicitWidth: 40; implicitHeight: 40; radius: 12
        color: Theme.alpha(Theme.primary, 0.12)
        Icon { anchors.centerIn: parent; text: root.icon; size: 20; color: Theme.primary }
    }
    // la explicación queda escondida tras una «i» junto al título (Personalizar se leía saturado de textos);
    // con un clic se despliega y con otro se cierra
    property bool helpOpen: false
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 4
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Txt { Layout.fillWidth: !infoBtn.visible; Layout.maximumWidth: implicitWidth; text: root.title; font.weight: Font.DemiBold; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
            Rectangle {
                id: infoBtn
                visible: root.help !== ""
                implicitWidth: 22; implicitHeight: 22; radius: 11
                color: infoArea.containsMouse || root.helpOpen ? Theme.alpha(Theme.primary, 0.18) : "transparent"
                Behavior on color { ColorAnimation { duration: Theme.animFast } }
                Icon {
                    anchors.centerIn: parent
                    text: "info"
                    size: 16
                    color: infoArea.containsMouse || root.helpOpen ? Theme.primary : Theme.fgMuted
                }
                MouseArea {
                    id: infoArea
                    anchors.fill: parent
                    anchors.margins: -8                  // se toca en 38×38 aunque se vea de 22
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.helpOpen = !root.helpOpen
                }
            }
            Item { Layout.fillWidth: infoBtn.visible }
        }
        Txt {
            visible: root.help !== "" && root.helpOpen
            opacity: visible ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.anim } }
            Layout.fillWidth: true
            text: root.help
            color: Theme.fgMuted
            font.pixelSize: Theme.textSmall
            wrapMode: Text.WordWrap
            lineHeight: 1.25
            maximumLineCount: 3
            elide: Text.ElideRight
        }
    }
    Item {
        id: holder
        implicitWidth: childrenRect.width
        implicitHeight: childrenRect.height
    }
}
