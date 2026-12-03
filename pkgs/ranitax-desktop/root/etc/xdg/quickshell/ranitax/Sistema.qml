pragma Singleton
// RanitaxOS: estado del equipo (red, Bluetooth, sonido, batería, brillo, luz nocturna, ventilador,
// actualizaciones) y las acciones para cambiarlo. Lo usan la barra y el centro de control.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

Singleton {
    id: s

    // ---- Red ----
    readonly property var dispositivos: Networking.devices.values
    readonly property var wifi: {
        for (const d of dispositivos)
            if (d.type === DeviceType.Wifi)
                return d;
        return null;
    }
    readonly property bool cable: {
        for (const d of dispositivos)
            if (d.type === DeviceType.Wired && d.connected)
                return true;
        return false;
    }
    readonly property var redesWifi: wifi ? wifi.networks.values : []
    readonly property var redWifi: {
        for (const n of redesWifi)
            if (n.connected)
                return n;
        return null;
    }
    readonly property bool wifiEncendido: Networking.wifiEnabled
    readonly property string iconoRed: cable ? "󰈀" : !wifiEncendido ? "󰤮" : redWifi ? iconoSenal(redWifi.signalStrength) : "󰤯"
    readonly property string nombreRed: cable ? "Conectado por cable" : redWifi ? redWifi.name : wifiEncendido ? "Sin conexión" : "Apagado"

    function iconoSenal(x) {
        return x > 0.8 ? "󰤨" : x > 0.6 ? "󰤥" : x > 0.4 ? "󰤢" : x > 0.2 ? "󰤟" : "󰤯";
    }
    function alternarWifi() {
        Networking.wifiEnabled = !Networking.wifiEnabled;
    }
    function buscarRedes(si) {
        if (wifi)
            wifi.scannerEnabled = si;
    }

    // ---- Bluetooth ----
    readonly property var bt: Bluetooth.defaultAdapter
    readonly property bool btEncendido: bt ? bt.enabled : false
    readonly property var btConectados: {
        if (!bt)
            return [];
        return bt.devices.values.filter(d => d.connected);
    }
    readonly property string iconoBt: !btEncendido ? "󰂲" : btConectados.length > 0 ? "󰂱" : "󰂯"
    readonly property string nombreBt: !bt ? "Servicio apagado" : !btEncendido ? "Apagado" : btConectados.length > 0 ? btConectados[0].name : "Encendido"

    function alternarBt() {
        // Sin adaptador visible el servicio está apagado: ranitax-bluetooth lo enciende (pide contraseña).
        if (bt)
            bt.enabled = !bt.enabled;
        else
            Quickshell.execDetached(["ranitax-bluetooth"]);
    }

    // ---- Sonido ----
    readonly property var salida: Pipewire.defaultAudioSink
    readonly property var entrada: Pipewire.defaultAudioSource
    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource]
    }
    readonly property real volumen: salida && salida.audio ? salida.audio.volume : 0
    readonly property bool silencio: salida && salida.audio ? salida.audio.muted : false
    readonly property bool micSilencio: entrada && entrada.audio ? entrada.audio.muted : false
    readonly property string iconoVolumen: silencio || volumen < 0.01 ? "󰝟" : volumen < 0.34 ? "󰕿" : volumen < 0.67 ? "󰖀" : "󰕾"

    function fijarVolumen(v) {
        if (salida && salida.audio) {
            salida.audio.muted = false;
            salida.audio.volume = Math.max(0, Math.min(1, v));
        }
    }
    function alternarSilencio() {
        if (salida && salida.audio)
            salida.audio.muted = !salida.audio.muted;
    }

    // ---- Batería ----
    readonly property var bateria: UPower.displayDevice
    readonly property bool hayBateria: bateria ? bateria.isLaptopBattery : false
    readonly property real carga: {
        if (!bateria)
            return 0;
        const p = bateria.percentage;
        return p > 1 ? p / 100 : p;
    }
    readonly property bool cargando: bateria ? (bateria.state === UPowerDeviceState.Charging || bateria.state === UPowerDeviceState.FullyCharged || bateria.state === UPowerDeviceState.PendingCharge) : false
    readonly property string iconoBateria: {
        if (cargando)
            return "󰂄";
        const n = ["󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"];
        return n[Math.max(0, Math.min(9, Math.floor(carga * 10)))];
    }

    // ---- Brillo (solo si hay pantalla con luz regulable) ----
    property real brillo: -1
    property real brilloPedido: -1

    function leerBrillo() {
        lectorBrillo.running = true;
    }
    function fijarBrillo(v) {
        brillo = Math.max(0.02, Math.min(1, v));
        brilloPedido = brillo;
        retrasoBrillo.restart();
    }

    Process {
        id: lectorBrillo
        command: ["brightnessctl", "-m", "-c", "backlight", "info"]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = this.text.trim().split(",");
                s.brillo = p.length >= 4 ? parseInt(p[3]) / 100 : -1;
            }
        }
    }
    // Agrupa los movimientos del deslizador: un solo brightnessctl cada 80 ms.
    Timer {
        id: retrasoBrillo
        interval: 80
        onTriggered: Quickshell.execDetached(["brightnessctl", "-q", "-c", "backlight", "set", Math.round(s.brilloPedido * 100) + "%"])
    }

    // ---- Luz nocturna (hyprsunset) ----
    property bool luzNocturna: false

    function alternarLuzNocturna() {
        luzNocturna = !luzNocturna;
        Quickshell.execDetached(["ranitax-nightlight", luzNocturna ? "on" : "off"]);
    }

    Process {
        id: lectorLuz
        command: ["pgrep", "-x", "hyprsunset"]
        onExited: code => s.luzNocturna = code === 0
    }

    // ---- Perfil del ventilador (asusctl; vacío si no es un ASUS) ----
    property string perfil: ""

    function siguientePerfil() {
        Quickshell.execDetached(["sh", "-c", "asusctl profile next >/dev/null 2>&1"]);
        retrasoPerfil.restart();
    }

    Process {
        id: lectorPerfil
        command: ["/usr/lib/ranitax/waybar-asus"]
        stdout: StdioCollector {
            onStreamFinished: s.perfil = this.text.trim()
        }
    }
    Timer {
        id: retrasoPerfil
        interval: 600
        onTriggered: lectorPerfil.running = true
    }

    // ---- Actualizaciones pendientes (cada 30 minutos) ----
    property int actualizaciones: 0

    Process {
        id: lectorActualizaciones
        command: ["/usr/lib/ranitax/waybar-updates"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(this.text);
                    const m = /\d+/.exec(j.text || "");
                    s.actualizaciones = m ? parseInt(m[0]) : 0;
                } catch (e) {
                    s.actualizaciones = 0;
                }
            }
        }
    }
    Timer {
        interval: 30 * 60 * 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            // En el USB en vivo no tiene sentido buscar actualizaciones.
            if (!Estado.enVivo)
                lectorActualizaciones.running = true;
        }
    }

    // ---- Tiempo encendido ----
    property string encendido: ""

    Process {
        id: lectorEncendido
        command: ["sh", "-c", "uptime -p | sed 's/^up //'"]
        stdout: StdioCollector {
            onStreamFinished: {
                s.encendido = this.text.trim().replace(/days?/, "d").replace(/hours?/, "h").replace(/minutes?/, "min").replace(/,/g, "");
            }
        }
    }

    // Al abrir el centro de control se refresca lo que no avisa solo.
    function refrescar() {
        leerBrillo();
        lectorLuz.running = true;
        lectorPerfil.running = true;
        lectorEncendido.running = true;
    }

    Component.onCompleted: refrescar()
}
