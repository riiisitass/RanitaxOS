import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// Zona del sistema: bandeja, actualizaciones, estado, hora, notificaciones y apagado.
// La usan la barra superior y, en el modo «una sola barra», la barra de tareas.
RowLayout {
    id: root

    required property var window
    property bool compact: false
    property bool showClock: true
    property bool islandAware: false     // barra de arriba: si la isla muestra la hora, aquí solo la fecha
    property bool segmented: false       // barra superior: tarjetas modulares independientes RanitaxOS
    property bool floating: true
    // píldoras de cristal (Atomic, barra flotante en tarjetas): mismo cristal claro que la izquierda de la barra
    readonly property bool glassPills: Atomic.on && segmented && floating
    readonly property real glassDim: Theme.glassClarity
    spacing: segmented ? 6 : 4

    // Bandeja del sistema (solo visible cuando hay íconos activos)
    Card {
        visible: trayItem.visible
        glassOn: root.glassPills
        glassDim: root.glassDim
        implicitWidth: root.segmented ? trayItem.implicitWidth + 12 : trayItem.implicitWidth
        implicitHeight: root.segmented ? 40 : 34
        radius: 13
        color: root.segmented && root.floating ? Theme.alpha(Theme.panelBase, Theme.glassOpacity("bar")) : "transparent"
        border.width: root.segmented && root.floating && !glassOn ? 1 : 0
        border.color: Theme.alpha(Theme.fg, 0.10)
        Tray {
            id: trayItem
            anchors.centerIn: parent
            window: root.window
            showDivider: !root.segmented
            visible: Settings.dock.showTray && items.length > 0
        }
    }

    // actualizaciones disponibles
    Rectangle {
        visible: Updates.count > 0 && Settings.dock.showUpdates
        implicitWidth: updRow.implicitWidth + 18
        implicitHeight: root.segmented ? 40 : 34
        radius: root.segmented ? 13 : 17
        color: updArea.containsMouse ? Theme.alpha(Theme.primary, 0.28) : Theme.alpha(Theme.primary, 0.16)
        border.width: root.segmented ? 1 : 0
        border.color: Theme.alpha(Theme.primary, 0.40)
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
        RowLayout {
            id: updRow
            anchors.centerIn: parent
            spacing: 6
            Icon { text: "system_update_alt"; size: 18; fill: 1; color: Theme.primary }
            Txt { text: Updates.count; font.weight: Font.Bold; color: Theme.primary }
        }
        MouseArea {
            id: updArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Updates.update()
        }
    }

    // «Más tarde» en el aviso de reinicio: queda este botón para reiniciar cuando quieras
    Rectangle {
        visible: Updates.rebootNeeded && !Updates.rebootAsk
        implicitWidth: rbRow.implicitWidth + 22
        implicitHeight: root.segmented ? 40 : 34
        radius: root.segmented ? 13 : 17
        color: rbArea.containsMouse ? Theme.alpha(Theme.primary, 0.28) : Theme.alpha(Theme.primary, 0.16)
        border.width: root.segmented ? 1 : 0
        border.color: Theme.alpha(Theme.primary, 0.40)
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
        RowLayout {
            id: rbRow
            anchors.centerIn: parent
            spacing: 6
            Icon { text: "restart_alt"; size: 18; fill: 1; color: Theme.primary }
            Txt { text: "Reiniciar"; font.weight: Font.Bold; color: Theme.primary }
        }
        MouseArea {
            id: rbArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Updates.rebootAsk = true
        }
    }

    // Bloque 1: Estado del sistema (Red, BT, Audio + insignia verde de batería)
    Status { standalone: root.segmented; floating: root.floating; glassOn: root.glassPills; glassDim: root.glassDim }

    // Bloque 2: Calendario + Notificaciones en su propia tarjeta modular
    Card {
        glassOn: root.glassPills
        glassDim: root.glassDim
        implicitWidth: calNotifRow.implicitWidth + (root.segmented ? 10 : 0)
        implicitHeight: root.segmented ? 40 : 34
        radius: 13
        color: root.segmented && root.floating ? Theme.alpha(Theme.panelBase, Theme.glassOpacity("bar")) : "transparent"
        border.width: root.segmented && root.floating && !glassOn ? 1 : 0
        border.color: Theme.alpha(Theme.fg, 0.10)
        RowLayout {
            id: calNotifRow
            anchors.centerIn: parent
            spacing: 2
            Clock {
                id: clk
                compact: root.compact
                showDateIcon: root.segmented
                hideTime: root.islandAware && !!Shell.islandClock[root.window?.screen?.name ?? ""] || (root.islandAware && Shell.desktopClockVisibleOn(root.window?.screen))
                visible: root.showClock && (!hideTime || dateShown)
            }
            Rectangle {
                visible: root.segmented && clk.visible
                implicitWidth: 1
                implicitHeight: 16
                color: Theme.alpha(Theme.fg, 0.12)
            }
            Item {
                implicitWidth: 32
                implicitHeight: 32
                Rectangle {
                    anchors.fill: parent
                    radius: 9
                    color: notifArea.containsMouse ? Theme.alpha(Theme.fg, 0.10) : "transparent"
                    Behavior on color { ColorAnimation { duration: Theme.animFast } }
                }
                Icon {
                    anchors.centerIn: parent
                    size: 18
                    text: Notifs.count > 0 ? "notifications_active" : Settings.notifications.dnd ? "notifications_off" : "notifications"
                    color: Notifs.count > 0 ? Theme.primary : Settings.notifications.dnd ? Theme.fgMuted : Theme.fg
                }
                Rectangle {
                    visible: Notifs.count > 0
                    width: 7; height: 7; radius: 4
                    anchors.top: parent.top; anchors.right: parent.right
                    anchors.topMargin: 5; anchors.rightMargin: 5
                    color: Theme.primary
                }
                MouseArea {
                    id: notifArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Shell.toggleControlCenter()
                }
            }
        }
    }

    // Bloque 3: Botón independiente de sesión/apagado
    Card {
        glassOn: root.glassPills
        glassDim: root.glassDim
        stateColor: Shell.sessionOpen || pwrArea.containsMouse ? Theme.alpha(Theme.error, 0.18) : "transparent"
        implicitWidth: root.segmented ? 40 : 34
        implicitHeight: root.segmented ? 40 : 34
        radius: root.segmented ? 13 : height / 2
        color: Shell.sessionOpen || pwrArea.containsMouse
            ? Theme.alpha(Theme.error, 0.18)
            : (root.segmented && root.floating ? Theme.alpha(Theme.panelBase, Theme.glassOpacity("bar")) : "transparent")
        border.width: glassOn ? 0 : root.segmented ? (Shell.sessionOpen || pwrArea.containsMouse || root.floating ? 1 : 0) : 0
        border.color: Shell.sessionOpen || pwrArea.containsMouse ? Theme.alpha(Theme.error, 0.55) : Theme.alpha(Theme.fg, 0.10)
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
        Behavior on border.color { ColorAnimation { duration: Theme.animFast } }
        Icon {
            anchors.centerIn: parent
            size: 18
            text: "power_settings_new"
            color: Shell.sessionOpen || pwrArea.containsMouse ? Theme.error : Theme.fg
        }
        MouseArea {
            id: pwrArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Shell.toggleSession()
        }
    }
}
