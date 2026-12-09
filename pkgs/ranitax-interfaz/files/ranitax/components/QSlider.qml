import QtQuick
import qs.services

// Deslizador en píldora gruesa: relleno sólido del acento con el ícono adentro, a la izquierda (como los
// ajustes rápidos de Android / iOS). En cristal la pista es un velo con borde especular.
Item {
    id: root

    property real value: 0
    property string icon: ""
    signal moved(real value)
    signal iconClicked

    implicitHeight: 48

    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        color: Atomic.on ? Theme.alpha(Theme.veil, Theme.dark ? 0.08 : 0.07) : Theme.surfaceHighest
        border.width: Atomic.on ? 1 : 0
        border.color: Theme.glassRim

        Rectangle {
            id: fill
            width: Math.max(parent.height, parent.width * root.value)
            height: parent.height
            radius: height / 2
            color: Theme.primary
            Behavior on width { enabled: !drag.pressed; NumberAnimation { duration: Theme.animFast } }
        }

        // ícono dentro del relleno, en su propio círculo (clic: silenciar)
        Rectangle {
            anchors.left: parent.left
            anchors.leftMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            width: 36; height: 36; radius: 18
            color: iconArea.containsMouse ? Theme.alpha(Theme.primaryFg, 0.16) : "transparent"
            Behavior on color { ColorAnimation { duration: Theme.animFast } }
            Icon {
                anchors.centerIn: parent
                text: root.icon
                size: 22
                fill: 1
                color: Theme.primaryFg
            }
            MouseArea {
                id: iconArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.iconClicked()
            }
        }

        Txt {
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            verticalAlignment: Text.AlignVCenter
            text: Math.round(root.value * 100) + "%"
            font.pixelSize: Theme.textSmall
            font.weight: Font.Bold
            font.features: ({ "tnum": 1 })
            // sobre el relleno, el color del texto del acento; sobre la pista, el normal
            color: fill.width > track.width - 56 ? Theme.primaryFg : Theme.fg
        }
    }

    MouseArea {
        id: drag
        anchors.fill: parent
        anchors.leftMargin: 44
        cursorShape: Qt.PointingHandCursor
        function update(x) { root.moved(Math.max(0, Math.min(1, (x + 44) / root.width))); }
        onPressed: e => update(e.x)
        onPositionChanged: e => { if (pressed) update(e.x); }
        onWheel: e => root.moved(Math.max(0, Math.min(1, root.value + (e.angleDelta.y > 0 ? 0.05 : -0.05))))
    }
}
