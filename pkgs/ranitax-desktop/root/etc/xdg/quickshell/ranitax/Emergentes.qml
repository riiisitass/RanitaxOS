// RanitaxOS: notificaciones emergentes arriba a la derecha. Entran deslizándose, se van solas a los 6 s
// (no mientras el ratón está encima; las críticas se quedan) y siguen en el historial del centro de control.
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications

PanelWindow {
    id: ventana

    screen: Estado.pantalla
    visible: Notifs.emergentes.length > 0 && !Estado.centro
    anchors {
        top: true
        right: true
    }
    margins.top: 6
    margins.right: 10
    implicitWidth: 400
    implicitHeight: columna.implicitHeight + 4
    color: "transparent"
    exclusionMode: ExclusionMode.Normal
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "ranitax-avisos"

    Column {
        id: columna
        width: parent.width
        spacing: 8

        Repeater {
            model: Notifs.emergentes

            Aviso {
                id: tarjeta
                required property var modelData
                notif: modelData
                emergente: true
                width: columna.width

                // Entrada deslizándose desde la derecha
                property real desplazamiento: 40
                transform: Translate { x: tarjeta.desplazamiento }
                opacity: 1 - tarjeta.desplazamiento / 40
                Component.onCompleted: desplazamiento = 0
                Behavior on desplazamiento { NumberAnimation { duration: Tema.animLarga; easing.type: Easing.OutCubic } }

                onCerrada: Notifs.quitarEmergente(modelData)

                Timer {
                    interval: 6000
                    running: !tarjeta.encima && tarjeta.notif && tarjeta.notif.urgency !== NotificationUrgency.Critical
                    onTriggered: Notifs.quitarEmergente(tarjeta.modelData)
                }
                Connections {
                    target: tarjeta.notif
                    function onClosed() {
                        Notifs.quitarEmergente(tarjeta.modelData);
                    }
                }
            }
        }
    }
}
