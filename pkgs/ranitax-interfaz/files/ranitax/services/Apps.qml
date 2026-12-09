pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Lista de apps y búsqueda tolerante (sin tildes, por nombre, descripción y palabras clave).
Singleton {
    id: root

    property var lastLaunch: ({})
    property int launchCooldown: 500
    property var extraEntries: []
    property var iconPaths: ({})
    property double _lastScan: 0
    property bool _rescanQueued: false

    function iconPathFor(name: string): string {
        const raw = String(name || "").trim();
        if (!raw) return "";
        if (raw.startsWith("/")) return "file://" + raw;
        const hit = iconPaths[raw] || iconPaths[raw.toLowerCase()];
        return hit ? ("file://" + hit) : "";
    }

    readonly property var all: {
        // calamares.desktop («Instalar el sistema») duplica a «Instalar RanitaxOS» (ranitax-install): se oculta
        const base = DesktopEntries.applications.values
            .filter(a => !a.noDisplay && a.id !== "calamares" && a.id !== "io.calamares.calamares")
            .slice();
        if (extraEntries.length > 0) {
            const seen = { "calamares": true, "io.calamares.calamares": true };
            for (let i = 0; i < base.length; i++)
                seen[String(base[i].id || "").toLowerCase()] = true;
            for (let i = 0; i < extraEntries.length; i++) {
                const e = extraEntries[i];
                const k = String(e.id || "").toLowerCase();
                if (k && !seen[k]) {
                    seen[k] = true;
                    base.push(e);
                }
            }
        }
        return base.sort((a, b) => a.name.localeCompare(b.name, "es"));
    }
    // lo que muestra el menú de apps: sin las que se quitaron con clic derecho → «Quitar del menú» (siguen instaladas)
    readonly property var hidden: Settings.ui.hiddenApps ?? []
    // herramientas técnicas que traen los paquetes y confunden en el menú (siguen instaladas y abren por comando);
    // las cubren Personalizar, Mission Center, Celluloid, Bluetooth y Archivos
    readonly property var clutter: ["blueman-adapters", "kvantummanager", "lftp", "lstopo", "mpv", "nvtop", "qt6ct",
        "qv4l2", "qvidcap", "rofi", "rofi-theme-selector", "stoken-gui", "stoken-gui-small", "thunar-bulk-rename",
        "thunar-settings", "thunar-volman-settings", "vim", "xfce4-about", "xgps", "xgpsspeed"]
    readonly property var menu: all.filter(a => hidden.indexOf(a.id) < 0 && clutter.indexOf(a.id) < 0)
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

    function lookup(appId: string): var {
        const raw = String(appId || "").trim();
        if (!raw) return null;
        const low = raw.toLowerCase();
        const noExt = low.replace(/\.desktop$/, "");
        const check = (list, exact) => {
            for (let i = 0; i < list.length; i++) {
                const a = list[i];
                const id = String(a.id || "").toLowerCase();
                const idNoExt = id.replace(/\.desktop$/, "");
                const wm = String(a.startupWMClass || a.startupClass || "").toLowerCase();
                if (id === low || idNoExt === noExt || (wm && wm === low)) return a;
                if (!exact && (idNoExt.endsWith("." + noExt) || idNoExt === noExt.split(".").pop())) return a;
            }
            return null;
        };
        const nativeList = DesktopEntries.applications.values;
        return check(nativeList, true) ?? check(extraEntries, true) ?? check(nativeList, false) ?? check(extraEntries, false);
    }

    // Tras instalar o quitar apps: vuelve a leer los .desktop (incluidos Flatpak recién creados).
    function reload(): void {
        if (typeof DesktopEntries.rescan === "function") DesktopEntries.rescan();
        _lastScan = Date.now();
        if (scanProc.running) {
            _rescanQueued = true;
            return;
        }
        scanProc.running = true;
    }

    function refreshIfStale(): void {
        if ((Date.now() - _lastScan) > 8000) reload();
    }

    Component.onCompleted: reload()

    Process {
        id: scanProc
        command: [
            "python3", "-c",
            "import json, os, configparser\n"
            + "dirs = [\n"
            + "  os.path.expanduser('~/.local/share/applications'),\n"
            + "  os.path.expanduser('~/.local/share/flatpak/exports/share/applications'),\n"
            + "  '/var/lib/flatpak/exports/share/applications',\n"
            + "  '/usr/local/share/applications',\n"
            + "  '/usr/share/applications',\n"
            + "]\n"
            + "icon_roots = [\n"
            + "  os.path.expanduser('~/.local/share/flatpak/exports/share/icons/hicolor'),\n"
            + "  '/var/lib/flatpak/exports/share/icons/hicolor',\n"
            + "  os.path.expanduser('~/.local/share/icons/hicolor'),\n"
            + "  '/usr/share/icons/hicolor',\n"
            + "  '/usr/share/pixmaps',\n"
            + "]\n"
            + "icon_subs = ('scalable/apps', '256x256/apps', '128x128/apps', '512x512/apps', '64x64/apps', '48x48/apps', '')\n"
            + "icon_exts = ('.svg', '.png', '.webp', '.xpm')\n"
            + "def resolve_icon(icon_name, aid):\n"
            + "  if icon_name and os.path.isabs(icon_name) and os.path.isfile(icon_name):\n"
            + "    return icon_name\n"
            + "  names = []\n"
            + "  for c in (icon_name, aid):\n"
            + "    if c and c not in names: names.append(c)\n"
            + "  for n in names:\n"
            + "    has_ext = os.path.splitext(n)[1].lower() in icon_exts\n"
            + "    for r in icon_roots:\n"
            + "      if not os.path.isdir(r): continue\n"
            + "      for sub in icon_subs:\n"
            + "        base = os.path.join(r, sub) if sub else r\n"
            + "        if not os.path.isdir(base): continue\n"
            + "        if has_ext:\n"
            + "          p = os.path.join(base, n)\n"
            + "          if os.path.isfile(p): return p\n"
            + "        else:\n"
            + "          for ext in icon_exts:\n"
            + "            p = os.path.join(base, n + ext)\n"
            + "            if os.path.isfile(p): return p\n"
            + "  return ''\n"
            + "seen = set()\n"
            + "out = []\n"
            + "icons = {}\n"
            + "for d in dirs:\n"
            + "  if not os.path.isdir(d): continue\n"
            + "  try:\n"
            + "    names = sorted(os.listdir(d))\n"
            + "  except OSError:\n"
            + "    continue\n"
            + "  for fn in names:\n"
            + "    if not fn.endswith('.desktop'): continue\n"
            + "    aid = fn[:-8]\n"
            + "    low = aid.lower()\n"
            + "    if low in seen: continue\n"
            + "    p = os.path.join(d, fn)\n"
            + "    if not os.path.isfile(p): continue\n"
            + "    cp = configparser.ConfigParser(interpolation=None)\n"
            + "    cp.optionxform = str\n"
            + "    try:\n"
            + "      cp.read(p, encoding='utf-8')\n"
            + "    except Exception:\n"
            + "      continue\n"
            + "    if not cp.has_section('Desktop Entry'): continue\n"
            + "    sec = cp['Desktop Entry']\n"
            + "    if sec.get('Type', 'Application') != 'Application': continue\n"
            + "    if sec.get('NoDisplay', '').lower() == 'true' or sec.get('Hidden', '').lower() == 'true': continue\n"
            + "    seen.add(low)\n"
            + "    ic = sec.get('Icon', '')\n"
            + "    ic_path = resolve_icon(ic, aid)\n"
            + "    if ic_path:\n"
            + "      for k in (ic, ic.lower(), aid, low):\n"
            + "        if k and k not in icons: icons[k] = ic_path\n"
            + "    name = sec.get('Name[es_CL]') or sec.get('Name[es]') or sec.get('Name') or aid\n"
            + "    out.append({\n"
            + "      'id': aid,\n"
            + "      'name': name,\n"
            + "      'genericName': sec.get('GenericName[es]') or sec.get('GenericName', ''),\n"
            + "      'comment': sec.get('Comment[es]') or sec.get('Comment', ''),\n"
            + "      'keywords': sec.get('Keywords[es]') or sec.get('Keywords', ''),\n"
            + "      'categories': sec.get('Categories', ''),\n"
            + "      'icon': ic,\n"
            + "      'exec': sec.get('Exec', ''),\n"
            + "      'runInTerminal': sec.get('Terminal', '').lower() == 'true',\n"
            + "      'startupWMClass': sec.get('StartupWMClass', ''),\n"
            + "      'path': p,\n"
            + "      '_custom': True,\n"
            + "    })\n"
            + "print(json.dumps({'entries': out, 'icons': icons}, ensure_ascii=False))\n"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const parsed = JSON.parse(text || "{}");
                    if (Array.isArray(parsed)) {
                        root.extraEntries = parsed;
                    } else if (parsed && typeof parsed === "object") {
                        if (Array.isArray(parsed.entries)) root.extraEntries = parsed.entries;
                        if (parsed.icons && typeof parsed.icons === "object") root.iconPaths = parsed.icons;
                    }
                } catch (e) {}
            }
        }
        onExited: {
            if (root._rescanQueued) {
                root._rescanQueued = false;
                root.reload();
            }
        }
    }

    function _cleanExec(raw: string): string {
        return String(raw || "").replace(/%[uUfFdDnNickvm]/g, "").replace(/\s+/g, " ").trim();
    }

    function launch(app: var): void {
        if (!app)
            return;
        const key = app.id || app.name || "";
        const now = Date.now();
        if (key && root.lastLaunch[key] && (now - root.lastLaunch[key]) < root.launchCooldown)
            return;
        root.lastLaunch[key] = now;
        // LibreWolf: ranitax-librewolf cierra antes un LibreWolf sin ventanas que se quedaría con la orden
        if (/^librewolf$/i.test(app.id || "")) {
            Quickshell.execDetached(["ranitax-librewolf"]);
            return;
        }
        // Steam tarda en mostrar su ventana: se avisa para que no se abra dos veces
        if (/^(steam|com\.valvesoftware\.Steam)$/i.test(app.id || ""))
            Quickshell.execDetached(["notify-send", "-a", "Steam", "-i", "steam", "-h", "string:x-canonical-private-synchronous:steam",
                                     "Iniciando Steam…", "La primera vez puede tardar unos segundos."]);
        if (app.runInTerminal) {
            if (app.command && app.command.length > 0)
                Quickshell.execDetached(["kitty", "-e", ...app.command]);
            else {
                const c = _cleanExec(app.exec);
                if (c) Quickshell.execDetached(["kitty", "-e", "sh", "-c", c]);
            }
        } else if (app._custom || typeof app.execute !== "function") {
            if (app.path)
                Quickshell.execDetached(["gio", "launch", app.path]);
            else {
                const c = _cleanExec(app.exec);
                if (c) Quickshell.execDetached(c.split(/\s+/));
            }
        } else {
            try {
                app.execute();
            } catch (e) {
                if (app.command && app.command.length > 0)
                    Quickshell.execDetached(app.command);
                else if (app.exec)
                    Quickshell.execDetached(_cleanExec(app.exec).split(/\s+/));
            }
        }
    }

    // Abre una instancia nueva a través de Hyprland («hyprctl dispatch exec»): el proceso nace con el entorno de la
    // sesión (WAYLAND_DISPLAY, XDG_CURRENT_DESKTOP…) y no como hijo de la interfaz. Se usa cuando el dock tenía
    // una ventana que ya no existe. Si Hyprland no responde «ok», se lanza como siempre.
    function _quote(a: string): string { return "'" + String(a).replace(/'/g, "'\\''") + "'"; }
    function launchFresh(app: var): void {
        if (!app) return;
        const argv = /^librewolf$/i.test(app.id || "") ? ["ranitax-librewolf"]
            : app.command && app.command.length > 0 ? app.command
            : (app._custom && app.path) ? ["gio", "launch", app.path]
            : (app.exec ? _cleanExec(app.exec).split(/\s+/) : []);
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
