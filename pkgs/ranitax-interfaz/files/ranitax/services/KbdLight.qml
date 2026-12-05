pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Luz del teclado (brightnessctl, dispositivos «*::kbd_backlight» de los portátiles, como los ROG con asusd).
// Si el PC no tiene, `available` queda en false y no se muestra nada. Solo brillo: los colores RGB dependen de la marca.
// Idea tomada de Quantum Linux 2.0 (GPL-3.0-or-later, ver CREDITOS.md).
Singleton {
    id: root

    property bool available: false
    property string device: ""
    property int level: 0                 // nivel actual (0 = apagada)
    property int maxLevel: 0              // muchos teclados tienen 2 o 3 niveles; otros, 100 o 255
    readonly property real fraction: maxLevel > 0 ? level / maxLevel : 0

    function set(l: int): void {
        if (!available) return;
        level = Math.max(0, Math.min(maxLevel, l));
        setProc.command = ["brightnessctl", "-d", device, "set", String(level)];
        setProc.running = true;
    }
    // un toque: el siguiente nivel (y después apagada)
    function cycle(): void {
        if (!available) return;
        const stepN = maxLevel <= 4 ? 1 : Math.ceil(maxLevel / 3);
        set(level >= maxLevel ? 0 : Math.min(maxLevel, level + stepN));
    }
    function refresh(): void { probe.running = true; }
    // teclas de luz del teclado (Fn + F2/F3 en los ROG): un paso arriba o abajo
    function step(d: int): void {
        if (!available) return;
        const stepN = maxLevel <= 4 ? 1 : Math.ceil(maxLevel / 3);
        set(level + d * stepN);
    }

    Process {
        id: probe
        running: true
        command: ["sh", "-c", "brightnessctl -l -m -c leds 2>/dev/null | grep -i 'kbd_backlight' | head -1"]
        stdout: StdioCollector {
            onStreamFinished: {
                // formato: dispositivo,clase,actual,porcentaje%,máximo
                const p = text.trim().split(",");
                if (p.length >= 5 && parseInt(p[4]) > 0) {
                    root.device = p[0];
                    root.level = parseInt(p[2]);
                    root.maxLevel = parseInt(p[4]);
                    root.available = true;
                }
            }
        }
    }
    Process { id: setProc }
    IpcHandler {
        target: "kbdlight"
        function cycle(): void { root.cycle(); }
        function set(l: int): void { root.set(l); }
        function refresh(): void { root.refresh(); }
        function up(): void { root.step(1); }
        function down(): void { root.step(-1); }
    }
}
