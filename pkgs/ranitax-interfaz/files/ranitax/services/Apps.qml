pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Lista de apps y búsqueda tolerante (sin tildes, por nombre, descripción y palabras clave).
Singleton {
    id: root

    property var lastLaunch: ({})
    property int launchCooldown: 500

    readonly property var all: DesktopEntries.applications.values
        .filter(a => !a.noDisplay)
        .slice()
        .sort((a, b) => a.name.localeCompare(b.name, "es"))
    // lo que muestra el menú de apps: sin las que se quitaron con clic derecho → «Quitar del menú» (siguen instaladas)
    readonly property var hidden: Settings.ui.hiddenApps ?? []
    readonly property var menu: hidden.length ? all.filter(a => hidden.indexOf(a.id) < 0) : all
    function hide(id: string): void {
        if (id && hidden.indexOf(id) < 0) Settings.setUi("hiddenApps", hidden.concat([id]));
    }
    function unhideAll(): void { Settings.setUi("hiddenApps", []); }

    function normalize(s: string): string {
        return (s ?? "").normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase();
    }

    function search(query: string): var {
        const q = normalize(query.trim());
        if (!q)
            return menu;
        const scored = [];
        for (let i = 0; i < menu.length; i++) {
            const app = menu[i];
            const name = normalize(app.name);
            let score = -1;
            if (name.startsWith(q))
                score = 0;
            else if (name.indexOf(" ") >= 0 && name.split(/\s+/).some(w => w.startsWith(q)))
                score = 1;
            else if (name.includes(q))
                score = 2;
            else if (normalize(app.genericName).includes(q) || normalize(app.keywords).includes(q) || normalize(app.id).includes(q))
                score = 3;
            else if (normalize(app.comment).includes(q) || normalize(app.categories).includes(q))
                score = 4;
            if (score >= 0)
                scored.push({ app: app, score: score });
        }
        scored.sort((a, b) => {
            if (a.score !== b.score)
                return a.score - b.score;
            return a.app.name.localeCompare(b.app.name, "es");
        });
        const out = [];
        for (let i = 0; i < scored.length; i++)
            out.push(scored[i].app);
        return out;
    }

    // Tras instalar o quitar apps: vuelve a leer los .desktop (si esta versión de Quickshell no vigila las carpetas sola)
    function reload(): void {
        if (typeof DesktopEntries.rescan === "function") DesktopEntries.rescan();
    }

    function launch(app: DesktopEntry): void {
        if (!app)
            return;
        const key = app.id || app.name || "";
        const now = Date.now();
        if (key && root.lastLaunch[key] && (now - root.lastLaunch[key]) < root.launchCooldown)
            return;
        root.lastLaunch[key] = now;
        // Steam tarda en mostrar su ventana: se avisa para que no se abra dos veces
        if (/^(steam|com\.valvesoftware\.Steam)$/i.test(app.id || ""))
            Quickshell.execDetached(["notify-send", "-a", "Steam", "-i", "steam", "-h", "string:x-canonical-private-synchronous:steam",
                                     "Iniciando Steam…", "La primera vez puede tardar unos segundos."]);
        if (app.runInTerminal) {
            if (app.command && app.command.length > 0)
                Quickshell.execDetached(["kitty", "-e", ...app.command]);
            else
                Quickshell.execDetached(["kitty", "-e", app.exec || ""]);
        } else {
            try {
                app.execute();
            } catch (e) {
                if (app.command && app.command.length > 0)
                    Quickshell.execDetached(app.command);
                else if (app.exec)
                    Quickshell.execDetached(app.exec.split(/\s+/));
            }
        }
    }

    // Abre una instancia nueva a través de Hyprland («hyprctl dispatch exec»): el proceso nace con el entorno de la
    // sesión (WAYLAND_DISPLAY, XDG_CURRENT_DESKTOP…) y no como hijo de la interfaz. Se usa cuando el dock tenía
    // una ventana que ya no existe. Si Hyprland no responde «ok», se lanza como siempre.
    function _quote(a: string): string { return "'" + String(a).replace(/'/g, "'\\''") + "'"; }
    function launchFresh(app: DesktopEntry): void {
        if (!app) return;
        const argv = app.command && app.command.length > 0 ? app.command : (app.exec ? app.exec.split(/\s+/) : []);
        if (!argv.length || app.runInTerminal) { launch(app); return; }
        const cmd = argv.map(_quote).join(" ");
        if (cmd.indexOf("]==]") >= 0) { launch(app); return; }
        freshProc.app = app;
        freshProc.command = ["hyprctl", "dispatch", `hl.dsp.exec_cmd([==[${cmd}]==])`];
        freshProc.running = true;
    }
    Process {
        id: freshProc
        property var app: null
        stdout: StdioCollector {
            onStreamFinished: {
                const a = freshProc.app;
                freshProc.app = null;
                if (a && text.trim().toLowerCase() !== "ok") {
                    root.lastLaunch = ({});
                    root.launch(a);
                }
            }
        }
    }

    // ranitax-apps-pendientes: al terminar de instalar, que aparezcan en el menú y el dock
    IpcHandler {
        target: "apps"
        function reload(): void { root.reload(); }
    }
}
