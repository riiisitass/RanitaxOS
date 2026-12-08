import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services

// Notificaciones emergentes arriba a la derecha.
PanelWindow {
    id: win

    // con la isla dinámica, las notificaciones salen de ella (modules/island)
    readonly property bool islandOn: !Serp.on && Settings.layout.topBar.island
    // dónde aparecen (Personalizar → Notificaciones) y desde qué lado entran (+1 derecha, -1 izquierda)
    readonly property string npos: Settings.notifications.position ?? "top-right"
    readonly property real side: npos.endsWith("left") ? -1 : 1
    visible: !islandOn && Notifs.popups.length > 0 && !Shell.controlCenterOpen
    screen: Wm.screen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "ranitax-notifications"
    anchors {
        top: win.npos.startsWith("top")
        bottom: win.npos.startsWith("bottom")
        right: win.npos.endsWith("right")
        left: win.npos.endsWith("left")
    }
    margins { top: 8; bottom: 8; left: 10; right: 10 }
    implicitWidth: 400
    implicitHeight: column.implicitHeight
    color: "transparent"

    ColumnLayout {
        id: column
        width: parent.width
        spacing: 8

        Repeater {
            model: win.visible ? Notifs.popups : []

            NotifCard {
                id: card
                required property var modelData
                notif: modelData
                popup: true
                preview: Settings.notifications.showPreview ?? true
                Layout.fillWidth: true

                // Se esconde sola (queda en el historial del centro de control).
                // La barrita de abajo muestra el tiempo que le queda; se pausa con el mouse encima.
                // El tiempo base se multiplica por el factor de duración (Personalizar → Notificaciones).
                readonly property int life: Math.round((card.notif.expireTimeout > 0 ? card.notif.expireTimeout : 6000)
                                                       * Math.max(0.3, Math.min(3, Settings.notifications.durationFactor ?? 1)))
                property real remain: 1
                NumberAnimation on remain {
                    id: lifeAnim
                    from: 1
                    to: 0
                    duration: card.life
                    paused: hover.hovered || drag.active
                    onFinished: Notifs.dismissPopup(card.notif)
                }
                HoverHandler { id: hover }

                Rectangle {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: parent.radius
                    anchors.bottomMargin: 4
                    width: (parent.width - 2 * parent.radius) * card.remain
                    height: 3
                    radius: 1.5
                    opacity: 0.8
                    color: Theme.primary
                }

                // Arrastrar hacia afuera (hacia su borde) la descarta
                DragHandler {
                    id: drag
                    target: null
                    xAxis.enabled: true
                    yAxis.enabled: false
                    onActiveChanged: {
                        if (!active) {
                            if (Math.abs(slide.x) > 120) Notifs.dismissPopup(card.notif);
                            else slide.x = 0;
                        }
                    }
                    onTranslationChanged: if (active) slide.x = win.side > 0 ? Math.max(0, translation.x) : Math.min(0, translation.x)
                }

                // Entrada: llega desde su lado (derecha o izquierda) con un rebote suave
                opacity: Math.max(0, 1 - Math.abs(slide.x) / 300) * appear
                property real appear: 0
                scale: 0.9 + 0.1 * appear
                transformOrigin: win.side > 0 ? Item.Right : Item.Left
                transform: Translate {
                    id: slide
                    x: 420 * win.side
                    Behavior on x { enabled: !drag.active; NumberAnimation { duration: 480; easing.type: Easing.OutBack; easing.overshoot: 1.1 } }
                }
                Behavior on appear { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                Component.onCompleted: { appear = 1; slide.x = 0; }
            }
        }
    }
}
