pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Luz nocturna (Personalizar → Pantalla y centro de control): mantiene hyprsunset corriendo con la calidez elegida
// mientras corresponda (manual, en un horario o de 19:00 a 07:00 con «Al atardecer»).
Singleton {
    id: root

    readonly property var d: Settings.display
    property date now: new Date()
    Timer { interval: 60000; running: root.d.nightLight && root.d.nightMode !== "manual"; repeat: true; onTriggered: root.now = new Date() }

    function minutes(hhmm: string): int {
        const p = (hhmm || "00:00").split(":").map(Number);
        return (p[0] || 0) * 60 + (p[1] || 0);
    }
    function inRange(from: int, to: int): bool {
        const m = now.getHours() * 60 + now.getMinutes();
        return from <= to ? (m >= from && m < to) : (m >= from || m < to);
    }

    readonly property bool active: {
        if (!d.nightLight) return false;
        if (d.nightMode === "schedule") return inRange(minutes(d.nightFrom), minutes(d.nightTo));
        if (d.nightMode === "sunset") return inRange(19 * 60, 7 * 60);
        return true;
    }
    readonly property int temperature: Math.max(2500, Math.min(6000, d.temperature || 4000))

    // Al cambiar la calidez se reinicia hyprsunset (toma la temperatura al arrancar)
    property bool restarting: false
    onTemperatureChanged: if (active) { restarting = true; restartTimer.restart(); }
    Timer { id: restartTimer; interval: 250; onTriggered: root.restarting = false }

    Process {
        id: sunset
        running: root.ready && root.active && !root.restarting
        command: ["hyprsunset", "-t", String(root.temperature)]
    }
    // Una instancia que quedó de antes (ranitax-nightlight o una sesión anterior) se cierra al arrancar
    property bool ready: false
    Component.onCompleted: Quickshell.execDetached(["pkill", "-x", "hyprsunset"])
    Timer { interval: 600; running: true; onTriggered: root.ready = true }
}
