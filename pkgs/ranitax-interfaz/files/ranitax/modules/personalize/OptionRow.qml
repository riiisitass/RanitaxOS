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
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 4
        Txt { Layout.fillWidth: true; text: root.title; font.weight: Font.DemiBold }
        Txt {
            visible: root.help !== ""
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
