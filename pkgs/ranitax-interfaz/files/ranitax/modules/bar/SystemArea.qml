import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// Zona del sistema: avisos (actualizaciones, reinicio) y una píldora continua con bandeja,
// estado, hora (si toca), notificaciones y apagado. La usan la barra superior (segmented) y,
// en el modo «una sola barra», la barra de tareas (sin fondo propio: se funde con el dock).
RowLayout {
    id: root

    required property var window
    property bool compact: false
    property bool showClock: true
    // qué parte del reloj va aquí: "full" (hora y fecha), "time" (solo la hora) o "none".
    // La barra superior lleva el reloj al centro y solo lo pide aquí mientras la isla está ocupada.
    property string clockMode: showClock ? "full" : "none"
    property bool segmented: false       // barra superior: píldoras propias (flotantes o pegadas)
    property bool floating: true
    spacing: segmented ? 6 : 4

    // Aviso con el acento (actualizaciones, reinicio pendiente): va fuera de la píldora para destacar
    component Alert: Rectangle {
        id: alert
        property string icon: ""
        property string label: ""
        signal activated()
        implicitWidth: alertRow.implicitWidth + 24
        implicitHeight: root.segmented ? Theme.barPillHeight : 36
        radius: Theme.barRadius
        color: alertArea.containsMouse ? Theme.alpha(Theme.primary, 0.28) : Theme.alpha(Theme.primary, 0.16)
        border.width: 1
        border.color: Theme.alpha(Theme.primary, 0.40)
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
        RowLayout {
            id: alertRow
            anchors.centerIn: parent
            spacing: 6
            scale: alertArea.pressed ? 0.92 : 1
            Behavior on scale {
                NumberAnimation { duration: Theme.anim; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.springBezier }
            }
            Icon { text: alert.icon; size: 18; fill: 1; color: Theme.primary }
            Txt {
                Layout.maximumWidth: 110
                text: alert.label
                font.weight: Font.Bold
                color: Theme.primary
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
            }
        }
        MouseArea {
            id: alertArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: alert.activated()
        }
    }

    Alert {
        visible: Updates.count > 0 && Settings.dock.showUpdates
        icon: "system_update_alt"
        label: String(Updates.count)
        onActivated: Updates.update()
    }

    // «Más tarde» en el aviso de reinicio: queda este botón para reiniciar cuando quieras
    Alert {
        visible: Updates.rebootNeeded && !Updates.rebootAsk
        icon: "restart_alt"
        label: "Reiniciar"
        onActivated: Updates.rebootAsk = true
    }

    BarGroup {
        floating: root.segmented && root.floating

        // Bandeja del sistema (solo con íconos activos)
        BarSegment {
            id: traySeg
            visible: trayItem.visible
            interactive: false
            padH: 4
            Tray {
                id: trayItem
                window: root.window
                showDivider: false
                visible: Settings.dock.showTray && items.length > 0
            }
        }
        BarDivider { visible: traySeg.visible }

        // Red, Bluetooth, volumen y batería
        Status {}

        // Hora (y fecha en la barra de tareas): abre el calendario junto a ella
        BarDivider { visible: clockSeg.visible }
        BarSegment {
            id: clockSeg
            visible: root.clockMode !== "none"
            padH: 4
            active: Shell.calendarOpen && Shell.calendarAnchor === "right"
            onClicked: Shell.toggleCalendar("right")
            Clock {
                clickable: false
                compact: root.compact || root.clockMode === "time"
                showDateIcon: root.segmented
            }
        }

        // Notificaciones: abren el centro de control
        BarDivider {}
        BarSegment {
            padH: 8
            active: Shell.controlCenterOpen
            onClicked: Shell.toggleControlCenter()
            Item {
                implicitWidth: 20
                implicitHeight: 20
                Icon {
                    anchors.centerIn: parent
                    size: 18
                    text: Notifs.count > 0 ? "notifications_active" : Settings.notifications.dnd ? "notifications_off" : "notifications"
                    color: Notifs.count > 0 ? Theme.primary : Settings.notifications.dnd ? Theme.fgMuted : Theme.fg
                }
                Rectangle {
                    visible: Notifs.count > 0
                    width: 8; height: 8; radius: 4
                    anchors.top: parent.top; anchors.right: parent.right
                    color: Theme.primary
                    border.width: 1
                    border.color: Theme.panelBase
                }
            }
        }

        // Sesión y apagado: tono de alerta al pasar el mouse
        BarDivider {}
        BarSegment {
            id: pwrSeg
            padH: 8
            tone: Theme.error
            neutral: false
            active: Shell.sessionOpen
            onClicked: Shell.toggleSession()
            Icon {
                size: 18
                text: "power_settings_new"
                color: pwrSeg.active || pwrSeg.hovered ? Theme.error : Theme.fg
                Behavior on color { ColorAnimation { duration: Theme.animFast } }
            }
        }
    }
}
