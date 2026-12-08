import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import qs.services
import qs.components

// Red, Bluetooth, volumen y batería, como tramo de la píldora del sistema (SystemArea).
// Clic: centro de control · clic derecho: redes Wi-Fi · rueda: volumen.
BarSegment {
    id: root

    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery?.isLaptopBattery ?? false
    readonly property real batPct: battery?.percentage ?? 0
    readonly property bool batPlugged: hasBattery && !UPower.onBattery
    readonly property bool batCharging: batPlugged && battery?.state !== UPowerDeviceState.FullyCharged && batPct < 0.99
    // El color sigue a la carga (no a si está enchufado): verde desde el 50 %,
    // ámbar entre 20 y 49 % y rojo por debajo del 20 %.
    readonly property color batAccent: batPct < 0.2 ? Theme.error : (batPct < 0.5 ? Theme.tertiary : Theme.primary)
    readonly property color iconColor: Shell.controlCenterOpen ? Theme.primary : Theme.fg

    padH: 10
    active: Shell.controlCenterOpen
    tone: Theme.primary
    neutral: false
    wantsWheel: true
    onClicked: mouse => mouse.button === Qt.RightButton ? Shell.openWifi() : Shell.toggleControlCenter()
    onWheeled: wheel => Audio.setVolume(Audio.volume + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))

    Icon { text: Net.icon; size: 18; color: root.iconColor }
    Icon { text: Bt.icon; size: 18; visible: Bt.enabled; color: root.iconColor }
    Icon { text: Audio.icon; size: 18; color: Audio.muted ? Theme.fgMuted : root.iconColor }
    // en «una sola barra» no está la píldora de la izquierda: el Modo Juego se avisa aquí
    Icon {
        text: "sports_esports"; size: 18; fill: 1; color: Theme.primary
        visible: Shell.gameMode && (Settings.layout.style === "single" || Settings.dock.position === "top")
    }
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
            spacing: 4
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
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
            }
        }
    }
}
