// Escritorios: puntos para los ocupados y una cápsula verde (que se estira con rebote) para el activo.
// Clic para ir; rueda del ratón para pasar al siguiente o al anterior.
import QtQuick
import Quickshell.Hyprland

Item {
    id: raiz

    property var monitor
    readonly property int activo: monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : 1
    readonly property var ocupados: Hyprland.workspaces.values.filter(w => w.toplevels.values.length > 0).map(w => w.id)
    readonly property int total: Math.max(5, activo, ...Hyprland.workspaces.values.filter(w => w.id > 0 && w.id < 11).map(w => w.id))

    implicitWidth: fila.implicitWidth + 8
    implicitHeight: 30

    function ir(id) {
        Hyprland.dispatch("hl.dsp.focus({ workspace = " + id + " })");
    }

    Row {
        id: fila
        anchors.centerIn: parent
        spacing: 7

        Repeater {
            model: raiz.total

            Rectangle {
                required property int index
                readonly property int ws: index + 1
                readonly property bool esActivo: ws === raiz.activo
                readonly property bool ocupado: raiz.ocupados.indexOf(ws) >= 0

                anchors.verticalCenter: parent.verticalCenter
                width: esActivo ? 30 : 10
                height: 10
                radius: 5
                color: esActivo ? Tema.verde : ocupado ? Tema.texto2 : Tema.alfa(Tema.texto2, 0.25)

                Behavior on width { NumberAnimation { duration: Tema.animLarga; easing.type: Easing.OutBack; easing.overshoot: 1.6 } }
                Behavior on color { ColorAnimation { duration: Tema.anim } }

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -5
                    cursorShape: Qt.PointingHandCursor
                    onClicked: raiz.ir(parent.ws)
                }
            }
        }
    }

    WheelHandler {
        onWheel: e => raiz.ir(e.angleDelta.y > 0 ? "\"e-1\"" : "\"e+1\"")
    }
}
