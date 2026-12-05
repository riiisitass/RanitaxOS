import QtQuick
import Quickshell
import Quickshell.Services.UPower

// Aviso de batería baja: una notificación al bajar del 20 %, del 10 % y del 5 % (las dos últimas urgentes).
// Cada aviso sale una sola vez por descarga; al enchufar el cargador vuelve a empezar.
// Idea tomada de Quantum Linux 2.0 (GPL-3.0-or-later, ver CREDITOS.md).
Scope {
    id: root
    readonly property var dev: UPower.displayDevice
    readonly property bool hasBattery: !!dev && dev.isLaptopBattery
    readonly property int pct: dev ? Math.round(dev.percentage * 100) : 100
    readonly property bool discharging: hasBattery && UPower.onBattery
    property int warned: 101                 // el umbral más bajo ya avisado en esta descarga

    function check(): void {
        if (!discharging) { warned = 101; return; }
        for (const t of [5, 10, 20]) {
            if (pct <= t) {
                if (warned > t) { warned = t; notify(t); }
                return;
            }
        }
    }
    function notify(t: int): void {
        const title = t === 5 ? "Conecta el cargador ya" : t === 10 ? "Batería muy baja" : "Batería baja";
        const body = (t === 5 ? "Queda {0} %: el PC se apagará pronto."
                   : t === 10 ? "Queda {0} %. Guarda tu trabajo y conecta el cargador."
                   : "Queda {0} %. Conecta el cargador pronto.").replace("{0}", pct);
        Quickshell.execDetached(["notify-send", "-a", "RanitaxOS", "-u", t <= 10 ? "critical" : "normal",
                                 "-i", t <= 10 ? "battery-caution" : "battery-low",
                                 "-h", "string:x-ranitax-icon:" + (t <= 10 ? "battery_alert" : "battery_2_bar"), title, body]);
    }

    onPctChanged: check()
    onDischargingChanged: check()
    Component.onCompleted: check()
}
