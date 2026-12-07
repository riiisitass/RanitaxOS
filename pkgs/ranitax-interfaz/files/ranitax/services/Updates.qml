pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Avisa cuando hay actualizaciones. Usa checkupdates (copia aparte de la base de
// pacman: no toca el sistema ni pide contraseña) y revisa cada 3 horas.
Singleton {
    id: root

    property int count: 0
    property int ranitaxCount: 0        // de ellas, cuántas son de RanitaxOS
    property var list: []               // [{ name, from, to, ranitax }]
    property bool checking: false
    property int notifiedFor: 0

    // ---- actualizador gráfico (contrato TSV: pkexec ribbit update --progreso)
    property bool dialogOpen: false
    property bool updating: false
    property string updateStatus: "idle"    // idle | running | ok | err | cancelled
    property string stepKey: ""             // buscar | instantanea | paquetes | flatpak | firmware | fin
    property string stepText: ""
    property string finalText: ""
    property var warnings: []
    property var logs: []

    readonly property real stepProgress: {
        if (updateStatus === "ok" || stepKey === "fin") return 1.0;
        const map = { buscar: 0.12, instantanea: 0.28, paquetes: 0.56, flatpak: 0.78, firmware: 0.92 };
        return map[stepKey] ?? (updating ? 0.08 : 0.0);
    }

    function sanitizeLog(s: string): string {
        return String(s || "").replace(/\x1b\[[0-9;?]*[ -/]*[@-~]/g, "").replace(/[\x00-\x08\x0b-\x1f\x7f]/g, "");
    }

    function appendLog(line: string): void {
        const clean = sanitizeLog(line);
        if (!clean) return;
        const next = logs.concat([clean]);
        logs = next.length > 400 ? next.slice(next.length - 400) : next;
    }

    function handleProgressLine(raw: string): void {
        const line = sanitizeLog((raw || "").replace(/\r$/, ""));
        if (!line) return;
        const parts = line.split("\t");
        const kind = parts[0];
        if (kind === "paso") {
            stepKey = parts[1] ?? "";
            stepText = parts.slice(2).join("\t") || stepKey;
            appendLog("› " + stepText);
        } else if (kind === "log") {
            const msg = parts.slice(1).join("\t");
            if (msg) appendLog(msg);
        } else if (kind === "aviso") {
            const msg = parts.slice(1).join("\t");
            if (msg) {
                warnings = warnings.concat([msg]);
                appendLog("Aviso: " + msg);
            }
        } else if (kind === "fin") {
            const res = parts[1] === "ok" ? "ok" : "err";
            const msg = parts.slice(2).join("\t");
            updateStatus = res;
            stepKey = "fin";
            if (msg) {
                stepText = msg;
                finalText = msg;
                appendLog(msg);
            }
        } else {
            appendLog(line);
        }
    }

    function startUpdate(): void {
        if (updateProc.running || netProc.running) return;
        warnings = [];
        logs = [];
        stepKey = "buscar";
        stepText = "Revisando la conexión a internet…";
        finalText = "";
        updateStatus = "running";
        updating = true;
        // Sin internet se avisa al instante, sin pedir contraseña ni lanzar pacman
        netProc.running = true;
    }

    readonly property string offlineText: "Sin conexión a internet — Conéctate a una red para buscar o instalar actualizaciones."
    function _fail(msg: string): void {
        updating = false;
        updateStatus = "err";
        stepKey = "";
        stepText = msg;
        finalText = msg;
        appendLog(msg);
    }

    // Cancelar (botón × o «Cancelar»): mata el sh que lanzó pkexec; ribbit lo nota y termina pacman limpiamente
    // Mientras pacman instala paquetes no se corta (dejaría el sistema a medias): la ventana se cierra y la
    // actualización termina sola en segundo plano.
    readonly property bool canAbort: updating && ["", "buscar", "instantanea"].includes(stepKey)
    function cancelUpdate(): void {
        if (updating && !canAbort) {
            dialogOpen = false;
            Quickshell.execDetached(["notify-send", "-a", "RanitaxOS", "-i", "system-software-update",
                                     "La actualización sigue en segundo plano",
                                     "Se están instalando paquetes: cortarlo ahora dejaría el sistema a medias. Te avisaremos al terminar."]);
            return;
        }
        netProc.running = false;
        if (updateProc.running) {
            root._cancelling = true;
            updateProc.signal(15);
            updateProc.running = false;
        }
        updating = false;
        updateStatus = "cancelled";
        stepText = "Actualización cancelada";
        finalText = "Cancelado: no se aplicaron cambios.";
        dialogOpen = false;
    }
    property bool _cancelling: false

    // nmcli: «full» = hay internet; «none», «limited» o «portal» = no. Sin NetworkManager se intenta igual.
    Process {
        id: netProc
        command: ["sh", "-c", "command -v nmcli >/dev/null || { echo full; exit 0; }; timeout 8 nmcli -t networking connectivity check 2>/dev/null || echo full"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!root.updating || root.updateStatus !== "running") return;
                const st = text.trim().toLowerCase();
                if (st === "none" || st === "limited" || st === "portal") {
                    root._fail(root.offlineText);
                    return;
                }
                root.stepText = "Solicitando autorización…";
                updateProc.running = true;
            }
        }
    }

    // Nunca colgado: si en 3 minutos no pasa de «buscar» (pacman -Sy ya tiene su propio límite de 2), se corta
    Timer {
        running: root.updating && root.stepKey === "buscar"
        interval: 180000
        onTriggered: {
            root.cancelUpdate();
            root._fail("Los servidores no respondieron a tiempo. Revisa tu conexión a internet e inténtalo de nuevo.");
            root.dialogOpen = true;
        }
    }

    function openTerminalUpdate(): void {
        Quickshell.execDetached(["ranitax-centro", "actualizar"]);
    }

    // ---- reinicio pendiente: el hook de pacman anota en /run qué paquetes requieren reinicio.
    readonly property string rebootFile: Quickshell.env("RANITAX_REBOOT_FILE") || "/run/ranitax/reboot-required"
    property var rebootPackages: []
    readonly property bool rebootNeeded: rebootPackages.length > 0
    property bool rebootAsk: false          // se muestra el aviso
    property double snoozedUntil: 0
    signal rebootPrompt()

    function checkReboot(): void { if (!rebootProc.running) rebootProc.running = true; }
    function snoozeReboot(): void { rebootAsk = false; snoozedUntil = Date.now() + 2 * 3600 * 1000; }
    function reboot(): void { Quickshell.execDetached(["systemctl", "reboot"]); }

    // Nombres que entiende cualquiera, para el aviso
    function friendly(): string {
        const names = { "linux-cachyos": "el kernel", "linux-cachyos-lts": "el kernel LTS", "mesa": "los drivers de video",
                        "nvidia-open": "el driver de NVIDIA", "ranitax-interfaz": "el escritorio", "hyprland": "el gestor de ventanas",
                        "systemd": "el sistema base", "glibc": "el sistema base", "librewolf": "LibreWolf", "steam": "Steam" };
        const out = [];
        for (const p of rebootPackages) {
            const n = names[p] ?? (p.startsWith("ranitax-") ? "las apps de RanitaxOS" : null);
            if (n && !out.includes(n)) out.push(n);
            if (out.length >= 3) break;
        }
        return out.length ? out.join(", ") : "";
    }
    Timer { interval: 60000; running: !Shell.gameMode && !(Wm.active?.fullscreen ?? false) && !Shell.locked; repeat: true; triggeredOnStart: true; onTriggered: root.checkReboot() }
    Timer {     // «Más tarde»: vuelve a preguntar a las 2 horas
        interval: 60000; running: root.rebootNeeded && !root.rebootAsk; repeat: true
        onTriggered: if (Date.now() >= root.snoozedUntil) root.rebootAsk = true
    }
    Process {
        id: rebootProc
        command: ["cat", root.rebootFile]
        stdout: StdioCollector {
            onStreamFinished: {
                const pk = text.split("\n").map(l => l.trim()).filter(l => l !== "");
                const had = root.rebootPackages.length;
                root.rebootPackages = pk;
                if (pk.length > had && Date.now() >= root.snoozedUntil) root.rebootAsk = true;
            }
        }
    }

    function check(): void {
        if (Shell.live) {
            checking = false;
            return;
        }
        if (!proc.running) {
            checking = true;
            proc.running = true;
        }
    }

    function checkFirstBoot(): void {
        if (!Shell.live && !Settings.ui.firstBootUpdatePrompted)
            check();
    }

    // Abre el actualizador con registro de progreso en vivo (pkexec ribbit update --progreso)
    function update(): void {
        dialogOpen = true;
        if (!updating) startUpdate();
    }

    // primera revisión rápida (15 s) en primer inicio si aún no se avisó, luego 2 min y cada 3 horas
    Timer { interval: !Settings.ui.firstBootUpdatePrompted ? 15000 : 120000; running: !Shell.live; onTriggered: root.check() }
    Timer { interval: 3 * 3600 * 1000; running: !Shell.live; repeat: true; onTriggered: root.check() }
    Connections {
        target: Net
        function onOnlineChanged(): void {
            if (Net.online && !Shell.live && !Settings.ui.firstBootUpdatePrompted)
                root.check();
        }
    }

    // ribbit/actualizador avisa al terminar: qs -c ranitax ipc call updates check
    IpcHandler {
        target: "updates"
        function check(): void { root.check(); root.checkReboot(); }
        function rebootPrompt(): void { root.rebootAsk = true; }
        function openDialog(): void { root.dialogOpen = true; }
        function runUpdate(): void { root.update(); }
    }

    Process {
        id: updateProc
        // pkexec se lanza desde un sh propio: para cancelar se mata ese sh (ribbit corre como root y vigila a su padre)
        command: ["sh", "-c", "pkexec ribbit update --progreso & wait $!"]
        stdout: SplitParser {
            onRead: line => root.handleProgressLine(line)
        }
        stderr: SplitParser {
            onRead: line => {
                const t = (line || "").trim();
                if (t) root.appendLog(t);
            }
        }
        onExited: (exitCode, exitStatus) => {
            root.updating = false;
            if (root._cancelling) {
                root._cancelling = false;
                return;
            }
            if (exitCode === 126 || exitCode === 127) {
                root.updateStatus = "cancelled";
                root.stepText = "Autorización cancelada";
                root.finalText = "Cancelado: no se aplicaron cambios.";
            } else if (root.updateStatus === "running") {
                if (exitCode === 0) {
                    root.updateStatus = "ok";
                    root.stepKey = "fin";
                    root.stepText = "Sistema actualizado";
                    root.finalText = "La actualización terminó correctamente.";
                } else {
                    root.updateStatus = "err";
                    root.stepText = "Error al actualizar";
                    root.finalText = "La actualización terminó con errores (código " + exitCode + ").";
                }
            }
            root.check();
            root.checkReboot();
            if (exitCode === 0) Apps.reload();
        }
    }

    Process {
        id: proc
        // también las apps de Flatpak (p. ej. Sober/Roblox deja de funcionar si no se actualiza)
        command: ["sh", "-c", "timeout 90 checkupdates 2>/dev/null; cu=$?; printf '!CU=%s\\n' \"$cu\"; pacman -Sl ranitax 2>/dev/null | awk '{print \"#\" $2}'; "
                  + "command -v flatpak >/dev/null && timeout 60 flatpak remote-ls --updates --app --columns=name,application,version 2>/dev/null "
                  + "| awk -F'\\t' 'NF >= 2 {print \"@\" $1 \"\\t\" $2 \"\\t\" $3}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const ranitax = {};
                const items = [];
                let cuCode = -1;
                for (const line of text.split("\n")) {
                    if (line.startsWith("!CU=")) { cuCode = parseInt(line.slice(4), 10); continue; }
                    if (line.startsWith("#")) { ranitax[line.slice(1)] = true; continue; }
                    if (line.startsWith("@")) {                    // Flatpak: nombre, id, versión nueva
                        const f = line.slice(1).split("\t");
                        items.push({ name: f[0] || f[1], from: "Flatpak", to: f[2] || "nueva", flatpak: true });
                        continue;
                    }
                    const m = line.match(/^(\S+) (\S+) -> (\S+)/);
                    if (m) items.push({ name: m[1], from: m[2], to: m[3] });
                }
                for (const it of items) it.ranitax = !!ranitax[it.name] || /^(ranitax-|ribbit$)/.test(it.name);
                items.sort((a, b) => (b.ranitax - a.ranitax) || a.name.localeCompare(b.name));
                root.list = items;
                root.count = items.length;
                root.ranitaxCount = items.filter(i => i.ranitax).length;
                root.checking = false;
                if (Shell.live) return;
                // Durante la bienvenida no se avisa: al terminarla, Welcome llama a checkFirstBoot()
                if (Settings.loaded && !Settings.ui.welcomed) return;
                const cuOk = (cuCode === 0 || cuCode === 2);
                if (!Settings.ui.firstBootUpdatePrompted) {
                    if (root.ranitaxCount > 0) {
                        Settings.setUi("firstBootUpdatePrompted", true);
                        root.notifiedFor = root.count;
                        Quickshell.execDetached(["notify-send", "-a", "RanitaxOS", "-i", "system-software-update",
                                                 "Hay una actualización disponible para RanitaxOS",
                                                 root.ranitaxCount + " mejoras de RanitaxOS (" + root.count + " paquetes en total). Pulsa «Actualizar ahora» para aplicarlas."]);
                        root.dialogOpen = true;
                        return;
                    }
                    if (cuOk) Settings.setUi("firstBootUpdatePrompted", true);
                }
                if (root.count > 0 && root.count !== root.notifiedFor) {
                    root.notifiedFor = root.count;
                    const extra = root.ranitaxCount > 0 ? ", con " + root.ranitaxCount + " mejoras de RanitaxOS" : "";
                    Quickshell.execDetached(["notify-send", "-a", "RanitaxOS", "-i", "system-software-update",
                                             "Hay " + root.count + " actualizaciones" + extra,
                                             "Toca el ícono de actualizaciones en la barra para instalarlas."]);
                }
            }
        }
    }
}
