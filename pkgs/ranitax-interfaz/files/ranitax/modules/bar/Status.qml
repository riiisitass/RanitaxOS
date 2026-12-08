import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import qs.services
import qs.components

// Red, Bluetooth, volumen y batería: un clic abre el centro de control.
// Es Card para poder llevar cristal en la barra flotante de Atomic (glassOn lo decide SystemArea).
Card {
    id: root
    glassOn: false
    stateColor: Shell.controlCenterOpen ? Theme.alpha(Theme.primary, 0.20) : area.containsMouse ? Theme.alpha(Theme.fg, 0.08) : "transparent"

    property bool standalone: false
    property bool floating: true
    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery?.isLaptopBattery ?? false
    readonly property real batPct: battery?.percentage ?? 0
    readonly property bool batPlugged: hasBattery && !UPower.onBattery
    readonly property bool batCharging: batPlugged && battery?.state !== UPowerDeviceState.FullyCharged && batPct < 0.99
    // El color sigue a la carga (no a si está enchufado): verde desde el 50 %,
    // ámbar entre 20 y 49 % y rojo por debajo del 20 %.
    readonly property color batAccent: batPct < 0.2 ? Theme.error : (batPct < 0.5 ? Theme.tertiary : Theme.primary)

    implicitWidth: row.implicitWidth + (standalone ? 18 : 20)
    implicitHeight: standalone ? 40 : 34
    radius: standalone ? 13 : height / 2
    color: Shell.controlCenterOpen
        ? Theme.alpha(Theme.primary, 0.20)
        : area.containsMouse
            ? (standalone ? Theme.surfaceHigh : Theme.alpha(Theme.fg, 0.10))
            : (standalone && floating ? Theme.alpha(Theme.panelBase, Theme.glassOpacity("bar")) : "transparent")
    border.width: glassOn ? 0 : standalone ? (Shell.controlCenterOpen || floating ? 1 : 0) : 0
    border.color: Shell.controlCenterOpen ? Theme.primary : Theme.alpha(Theme.fg, 0.10)
    Behavior on color { ColorAnimation { duration: Theme.animFast } }
    Behavior on border.color { ColorAnimation { duration: Theme.animFast } }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 8

        // Red: clic izquierdo abre el centro de control, clic derecho las redes
        Item {
            implicitWidth: 18
            implicitHeight: 18
            Icon {
                anchors.fill: parent
                text: Net.icon
                size: 18
                color: Shell.controlCenterOpen ? Theme.primary : Theme.fg
            }
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: e => e.button === Qt.RightButton ? Shell.openWifi() : Shell.toggleControlCenter()
            }
        }
        Icon { text: Bt.icon; size: 18; visible: Bt.enabled; color: Shell.controlCenterOpen ? Theme.primary : Theme.fg }
        Icon { text: Audio.icon; size: 18; color: Audio.muted ? Theme.fgMuted : (Shell.controlCenterOpen ? Theme.primary : Theme.fg) }
        Icon { text: "sports_esports"; size: 18; color: Theme.primary; visible: Shell.gameMode; fill: 1 }
        // Insignia propia de batería con tinte Ranitax
        Rectangle {
            visible: root.hasBattery
            implicitWidth: batRow.implicitWidth + 12
            implicitHeight: 24
            radius: 8
            color: Theme.alpha(root.batAccent, 0.16)
            border.width: 1
            border.color: Theme.alpha(root.batAccent, 0.34)
            RowLayout {
                id: batRow
                anchors.centerIn: parent
                spacing: 3
                Icon {
                    size: 15
                    color: root.batAccent
                    text: {
                        const p = root.batPct;
                        if (root.batCharging)
                            return "battery_charging_full";
                        if (root.batPlugged)
                            return "battery_full";
                        const level = Math.min(6, Math.floor(p * 7));
                        return p > 0.95 ? "battery_full" : "battery_" + level + "_bar";
                    }
                }
                Txt {
                    text: Math.round(root.batPct * 100) + "%"
                    font.pixelSize: Theme.textSmall
                    font.weight: Font.DemiBold
                    color: root.batAccent
                }
            }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: Shell.toggleControlCenter()
        onWheel: e => Audio.setVolume(Audio.volume + (e.angleDelta.y > 0 ? 0.05 : -0.05))
    }
}
