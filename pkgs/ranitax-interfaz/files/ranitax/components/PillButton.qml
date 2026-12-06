import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// Botón con texto (y opcionalmente ícono). `primary` lo pinta con el acento.
Rectangle {
    id: root

    property string text: ""
    property string icon: ""
    property bool primary: false
    // acción principal de alto contraste: acento lleno con texto sobre acento
    property bool strong: false
    property bool danger: false
    property bool enabled_: true
    property string tooltip: ""          // texto breve que aparece debajo al dejar el mouse encima
    signal clicked

    implicitWidth: row.implicitWidth + 32
    implicitHeight: 40
    radius: height / 2
    opacity: enabled_ ? 1 : 0.45
    color: strong ? (area.containsMouse ? Qt.lighter(Theme.primary, 1.10) : Theme.primary)
         : primary ? (area.containsMouse ? Qt.lighter(Theme.primaryContainer, 1.12) : Theme.primaryContainer)
         : danger && area.containsMouse ? Theme.alpha(Theme.error, 0.18)
         : area.containsMouse ? Theme.surfaceHighest : Theme.surfaceHigh
    scale: area.pressed ? 0.95 : 1
    Behavior on scale { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
    Behavior on color { ColorAnimation { duration: Theme.animFast } }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 8
        Icon {
            visible: root.icon !== ""
            text: root.icon
            size: 18
            color: root.strong ? Theme.primaryFg : root.primary ? Theme.primaryContainerFg : root.danger ? Theme.error : Theme.fg
        }
        Txt {
            text: root.text
            font.weight: Font.DemiBold
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
            color: root.strong ? Theme.primaryFg : root.primary ? Theme.primaryContainerFg : root.danger ? Theme.error : Theme.fg
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        enabled: root.enabled_
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
        onContainsMouseChanged: {
            if (containsMouse && root.tooltip !== "") tipTimer.restart();
            else { tipTimer.stop(); tipTimer.shown = false; }
        }
    }

    Timer { id: tipTimer; property bool shown: false; interval: 500; onTriggered: shown = true }
    Rectangle {
        visible: tipTimer.shown && root.tooltip !== ""
        z: 100
        anchors.top: parent.bottom
        anchors.topMargin: 8
        anchors.horizontalCenter: parent.horizontalCenter
        width: tipTxt.width + 24
        height: 32
        radius: 8
        color: Theme.surfaceHighest
        border.width: 1
        border.color: Theme.alpha(Theme.fg, 0.1)
        Txt {
            id: tipTxt
            anchors.centerIn: parent
            width: Math.min(implicitWidth, 280)
            text: root.tooltip
            font.pixelSize: Theme.textSmall
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
        }
    }
}
