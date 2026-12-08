pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Asistente con IA local (ranitax-ia + Ollama). Todo corre en este equipo: el motor escucha solo en
// 127.0.0.1 y se levanta únicamente con el asistente encendido y en uso (abierto, respondiendo o
// descargando), nunca durante el Modo Juego. Apagado en Personalizar: ningún proceso.
Singleton {
    id: root

    readonly property bool enabled: Settings.ai.enabled

    // equipo y motor (ribbit ia estado --tsv)
    property string engine: ""          // variante de Ollama instalada; "" = sin motor
    property string enginePkg: ""       // la que corresponde a esta gráfica
    property int ramGb: 0
    property string gpu: ""
    property int vramGb: 0
    property string recModel: ""        // "ninguno" si el equipo no da
    property real recSize: 0
    property string recWhy: ""
    property bool statusLoaded: false

    property var models: []             // [{ name, size }]
    readonly property string model: models.some(m => m.name === Settings.ai.model) ? Settings.ai.model : (models[0]?.name ?? "")
    property bool ready: false          // el motor responde

    property var messages: []           // [{ role: "user" | "assistant", content }]
    property bool busy: false
    property string error: ""

    property string pulling: ""         // modelo que se está descargando
    property real pullProgress: 0
    property string pullText: ""
    property bool installing: false
    property string installText: ""

    // el motor solo existe mientras hace falta; 2 minutos de gracia tras cerrar el panel
    readonly property bool wantServer: enabled && engine !== "" && !Shell.gameMode
                                       && (Shell.assistantOpen || busy || pulling !== "" || grace.running)
    Timer { id: grace; interval: 120000 }
    // el singleton nace cuando el panel o Personalizar lo usan: para entonces el panel ya se abrió
    Component.onCompleted: if (enabled) refreshStatus()
    Connections {
        target: Shell
        function onAssistantOpenChanged() {
            if (Shell.assistantOpen) { grace.stop(); root.refreshStatus(); }
            else grace.restart();
        }
        // el Modo Juego corta la respuesta en curso (el motor se apaga para no robarle memoria al juego)
        function onGameModeChanged() { if (Shell.gameMode) root.stop(); }
    }
    Connections {
        target: Settings.ai
        function onEnabledChanged() { if (!Settings.ai.enabled) { root.stop(); grace.stop(); } }
    }

    Process {
        id: server
        command: ["ranitax-ia", "servidor"]
        running: root.wantServer
        onRunningChanged: if (!running) root.ready = false
    }
    Timer {
        interval: 700
        repeat: true
        running: server.running && !root.ready
        onTriggered: if (!probe.running) probe.running = true
    }
    Process {
        id: probe
        command: ["ranitax-ia", "listo"]
        onExited: code => { if (code === 0 && server.running) { root.ready = true; root.refreshModels(); } }
    }

    function refreshStatus(): void {
        if (!statusProc.running) statusProc.running = true;
    }
    Process {
        id: statusProc
        command: ["ribbit", "ia", "estado", "--tsv"]
        stdout: SplitParser {
            onRead: line => {
                const c = line.split("\t");
                if (c[0] === "campo") {
                    const v = c[2] ?? "";
                    switch (c[1]) {
                    case "motor": root.engine = v; break;
                    case "paquete": root.enginePkg = v; break;
                    case "ram": root.ramGb = parseInt(v) || 0; break;
                    case "gpu": root.gpu = v; break;
                    case "vram": root.vramGb = parseInt(v) || 0; break;
                    }
                } else if (c[0] === "modelo") {
                    root.recModel = c[1] ?? "";
                    root.recSize = parseFloat(c[2]) || 0;
                    root.recWhy = c[3] ?? "";
                }
            }
        }
        onExited: root.statusLoaded = true
    }

    function refreshModels(): void {
        if (!modelsProc.running) { modelsProc._rows = []; modelsProc.running = true; }
    }
    Process {
        id: modelsProc
        property var _rows: []
        command: ["ranitax-ia", "modelos"]
        stdout: SplitParser {
            onRead: line => {
                const c = line.split("\t");
                if (c[0]) modelsProc._rows.push({ name: c[0], size: parseFloat(c[1]) || 0 });
            }
        }
        onExited: root.models = modelsProc._rows
    }

    // ------------------------------------------------------------ conversación
    // pregunta que espera a que el motor y el modelo estén listos (IPC «assistant ask»)
    property string pending: ""
    function ask(text: string): void {
        if (ready && model !== "" && !busy) send(text);
        else pending = text;
    }
    onReadyChanged: _flush()
    onModelChanged: _flush()
    onBusyChanged: _flush()
    function _flush(): void {
        if (pending !== "" && ready && model !== "" && !busy) { const t = pending; pending = ""; send(t); }
    }
    function lastReply(): string {
        const m = messages.filter(x => x.role === "assistant");
        return m.length ? m[m.length - 1].content : "";
    }

    function send(text: string): void {
        const t = text.trim();
        if (!t || busy || !ready || !model) return;
        error = "";
        messages = messages.concat([{ role: "user", content: t }, { role: "assistant", content: "" }]);
        busy = true;
        chatProc.command = ["ranitax-ia", "chat", model, "-"];
        chatProc.running = true;
        chatProc.write(JSON.stringify(messages.slice(0, -1)));
        chatProc.stdinEnabled = false;          // cierra la entrada: ranitax-ia ya tiene la conversación
    }
    function stop(): void {
        if (chatProc.running) chatProc.signal(15);
    }
    function clear(): void {
        stop();
        messages = [];
        error = "";
    }
    function _append(t: string): void {
        const m = messages.slice();
        const last = m[m.length - 1];
        m[m.length - 1] = { role: "assistant", content: last.content + t };
        messages = m;
    }
    Process {
        id: chatProc
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                if (line.startsWith("t\t"))
                    root._append(line.slice(2).replace(/\\(\\|n)/g, (_, c) => c === "n" ? "\n" : "\\"));
                else if (line.startsWith("fin\terr")) root.error = line.split("\t")[2] ?? "El motor falló";
            }
        }
        onExited: {
            root.busy = false;
            chatProc.stdinEnabled = true;
            // respuesta vacía (cortada o con error): no se deja una burbuja en blanco
            const m = root.messages;
            if (m.length && m[m.length - 1].role === "assistant" && m[m.length - 1].content === "")
                root.messages = m.slice(0, -1);
        }
    }

    // ----------------------------------------------------- motor y modelos
    function installEngine(): void {
        if (installing) return;
        installing = true;
        installText = "Pidiendo autorización…";
        installProc.running = true;
    }
    Process {
        id: installProc
        command: ["pkexec", "ribbit", "ia", "instalar", "--progreso"]
        stdout: SplitParser {
            onRead: line => {
                const c = line.split("\t");
                if (c[0] === "paso") root.installText = c[2] ?? "";
                else if (c[0] === "fin") root.installText = c[2] ?? "";
            }
        }
        onExited: code => {
            root.installing = false;
            if (code !== 0 && root.installText === "Pidiendo autorización…") root.installText = "No se instaló el motor.";
            root.refreshStatus();
        }
    }

    function pull(name: string): void {
        if (pulling !== "" || !name || name === "ninguno") return;
        pulling = name;
        pullProgress = 0;
        pullText = "Esperando al motor…";
        pullStart.restart();
    }
    // la descarga la hace el motor: se espera a que esté listo
    Timer {
        id: pullStart
        interval: 500
        repeat: true
        onTriggered: {
            if (root.pulling === "") { stop(); return; }
            if (!root.ready) return;
            stop();
            pullProc.command = ["ranitax-ia", "descargar", root.pulling];
            pullProc.running = true;
        }
    }
    Process {
        id: pullProc
        stdout: SplitParser {
            onRead: line => {
                const c = line.split("\t");
                if (c[0] === "progreso") { root.pullProgress = parseFloat(c[1]) || 0; root.pullText = c[2] ?? ""; }
                else if (c[0] === "fin" && c[1] === "err") root.error = c[2] ?? "No se pudo descargar";
            }
        }
        onExited: { root.pulling = ""; root.refreshModels(); }
    }
    function cancelPull(): void {
        pullStart.stop();
        if (pullProc.running) pullProc.signal(15);
        pulling = "";
    }

    function remove(name: string): void {
        if (removeProc.running) return;
        removeProc.command = ["ranitax-ia", "borrar", name];
        removeProc.running = true;
    }
    Process {
        id: removeProc
        onExited: root.refreshModels()
    }
}
