pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

// Gestor de ventanas (Hyprland) a través de protocolos estándar de Wayland:
// ventanas abiertas para la barra de tareas y la pantalla donde mostrar paneles.
Singleton {
    id: root

    readonly property var windows: ToplevelManager.toplevels.values
    readonly property var active: ToplevelManager.activeToplevel

    // Los paneles se abren en la pantalla de la ventana activa (o en la primera).
    readonly property var screen: active?.screens?.[0] ?? Quickshell.screens[0]

    // Ventanas cuyo id no coincide con su .desktop (Steam abre su interfaz como steamwebhelper)
    readonly property var aliases: ({ "steamwebhelper": "steam", "Steam": "steam", "steam_app_default": "steam" })
    function entryFor(appId: string): var {
        const k = aliases[appId] ?? appId;
        return DesktopEntries.byId(k) ?? DesktopEntries.heuristicLookup(k) ?? Apps.lookup(k);
    }
    // Las ventanas propias del shell llegan todas como «org.quickshell»: se distinguen por el título.
    readonly property var shellEntries: ({ "Personalizar": "ranitax-personalize", "Ranitax Store": "ranitax-store" })
    function winEntry(w: var): var {
        if (w?.appId === "org.quickshell")
            return root.shellEntries[w.title] ? DesktopEntries.byId(root.shellEntries[w.title]) : null;
        return entryFor(w?.appId ?? "");
    }
    function winId(w: var): string {
        const e = winEntry(w);
        if (e) return e.id;
        return w?.appId === "org.quickshell" ? "org.quickshell:" + (w.title ?? "") : (w?.appId ?? "");
    }
    function winIcon(w: var): string {
        if (!w) return "";
        if (w.appId === "org.quickshell")
            return winEntry(w)?.icon ?? (w.title === "Papelera" ? "user-trash" : "ranitax-personalize");
        return iconFor(w.appId);
    }
    function winName(w: var): string {
        if (!w) return "";
        if (w.appId === "org.quickshell") return winEntry(w)?.name ?? w.title ?? "";
        return nameFor(w.appId);
    }
    function iconFor(appId: string): string {
        if (appId === "org.quickshell") return "ranitax-personalize";
        if (appId.startsWith("org.quickshell:")) return appId === "org.quickshell:Papelera" ? "user-trash" : "ranitax-personalize";
        return entryFor(appId)?.icon ?? appId;
    }

    // Grupos de la barra de tareas: fijadas primero (en su orden) y luego las
    // demás abiertas. Cada grupo: { id, name, icon, entry, pinned, wins }.
    // Se cachea y solo se recalcula cuando cambia el estado real (evita parpadeo).
    property var groups: []

    function updateGroups(): void {
        const pinned = (Settings.dock.pinned ?? []).slice();
        const out = [];
        const byId = {};
        const add = (id, entry, isPinned) => {
            const g = { id, entry, pinned: isPinned, wins: [],
                        name: entry?.name ?? root.nameFor(id), icon: entry?.icon ?? root.iconFor(id) };
            byId[id] = g;
            out.push(g);
            return g;
        };
        for (let i = 0; i < pinned.length; i++) {
            const pid = pinned[i];
            const e = DesktopEntries.byId(pid) ?? DesktopEntries.heuristicLookup(pid);
            if (e)
                add(e.id, e, true);
            else
                add(pid, null, true);
        }
        for (let i = 0; i < root.windows.length; i++) {
            const w = root.windows[i];
            // ventana que Hyprland ya cerró (closewindow) aunque el protocolo de Wayland aún no la quite
            const h = root.hyprOf(w);
            if (h && root._closed[root._addr(h)]) continue;
            const e = root.winEntry(w);
            const id = root.winId(w);
            const g = byId[id] ?? add(id, e, false);
            if (g.wins.indexOf(w) === -1)
                g.wins.push(w);
        }
        groups = out;
    }

    Component.onCompleted: updateGroups()
    onWindowsChanged: updateGroups()
    Connections {
        target: ToplevelManager.toplevels
        function onValuesChanged(): void { root.updateGroups(); }
    }
    Connections {
        target: DesktopEntries.applications
        function onValuesChanged(): void { root.updateGroups(); }
    }
    Connections {
        target: Apps
        function onExtraEntriesChanged(): void { root.updateGroups(); }
    }
    Connections {
        target: Settings.dock
        function onPinnedChanged(): void { root.updateGroups(); }
    }

    // ------------------------------------------------- eventos de Hyprland (socket2)
    // Al cerrar una ventana se quita de inmediato del estado del dock: si quedaba una ventana «fantasma», el clic
    // intentaba enfocarla (sin efecto) en vez de abrir la app de nuevo.
    property var _closed: ({})          // direcciones cerradas (0x…) que aún podrían seguir en la lista de Wayland
    property int _wsTick: 0
    onActiveChanged: _wsTick++
    function _clean(addr: string): void {
        delete _origin[addr];
        _hidden = _hidden.filter(w => { const h = hyprOf(w); return h && _addr(h) !== addr; });
    }
    Connections {
        target: Hyprland
        function onRawEvent(event: var): void {
            const n = event.name;
            if (n === "closewindow") {
                const a = "0x" + String(event.data).split(",")[0].replace(/^0x/, "");
                root._closed[a] = true;
                root._wsTick++;
                root._clean(a);
                Hyprland.refreshToplevels();
                Qt.callLater(root.updateGroups);
            } else if (n === "openwindow") {
                const a = "0x" + String(event.data).split(",")[0].replace(/^0x/, "");
                delete root._closed[a];
                root._wsTick++;
                Qt.callLater(root.updateGroups);
            } else if (n === "workspace" || n === "workspacev2" || n === "focusedmon" || n === "focusedmonv2" || n === "activespecial") {
                root._wsTick++;
                Hyprland.refreshMonitors();
            } else if (n === "movewindow" || n === "movewindowv2") {
                root._wsTick++;
                Hyprland.refreshToplevels();
            }
        }
    }
    // Lo cerrado ya no hace falta recordarlo cuando Wayland también lo quitó
    onGroupsChanged: if (Object.keys(_closed).length > 64) _closed = ({})

    // Antes de enfocar o restaurar desde el dock: ¿sigue viva la ventana? Se pregunta a «hyprctl clients -j».
    // cb(vivas) recibe solo las ventanas cuya dirección aún existe (si hyprctl falla, se confía en la lista).
    property var _pendingChecks: []
    Process {
        id: clientsProc
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                let addrs = null;
                try { addrs = JSON.parse(text).map(c => String(c.address).toLowerCase()); } catch (e) { addrs = null; }
                const pend = root._pendingChecks;
                root._pendingChecks = [];
                for (const p of pend) {
                    const live = addrs === null ? p.wins : p.wins.filter(w => {
                        const h = root.hyprOf(w);
                        return !!h && addrs.indexOf(root._addr(h).toLowerCase()) >= 0;
                    });
                    if (live.length !== p.wins.length) root.updateGroups();
                    try { p.cb(live); } catch (e) { console.warn("Wm.withLive:", e); }
                }
            }
        }
    }
    function withLive(wins: var, cb: var): void {
        _pendingChecks = _pendingChecks.concat([{ wins: (wins ?? []).slice(), cb }]);
        if (!clientsProc.running) clientsProc.running = true;
    }

    // ------------------------------------------- ventanas atrapadas bajo la barra
    // Una ventana flotante arrastrada por encima de la barra superior deja su encabezado inalcanzable. Cuando la
    // ventana queda quieta (misma posición en dos revisiones, o sea, ya se soltó) se baja al área útil del monitor
    // (respetando lo reservado por la barra y la altura de la barra de título).
    property var _lastY: ({})
    Timer {
        interval: 1200
        repeat: true
        running: root.windows.length > 0 && !Shell.gameMode && !(root.active?.fullscreen ?? false)
        onTriggered: {
            Hyprland.refreshToplevels();
            Qt.callLater(root._keepReachable);
        }
    }
    Timer { interval: 30000; repeat: true; running: !Shell.gameMode && !(root.active?.fullscreen ?? false) && !Shell.locked; triggeredOnStart: true; onTriggered: Hyprland.refreshMonitors() }
    function _hasTitlebar(cls: string): bool {
        if (!cls || cls === "org.quickshell") return false;
        if (/^(org\.pulseaudio\.pavucontrol|org\.kde\..*|org\.xfce\..*|org\.vinegarhq\.Sober|space\.bigrat\.mocktail|org\.prismlauncher\..*|com\.obsproject\.Studio|org\.videolan\.VLC|org\.qbittorrent\.qBittorrent)$/.test(cls)) return true;
        if (/^([A-Za-z0-9_-]+\.[A-Za-z0-9_.-]+|librewolf|firefox|floorp|zen|vivaldi-stable|chromium|[Gg]oogle-chrome|brave-browser|[Ss]team|steamwebhelper|[Hh]eroic|[Cc]ode|discord|vesktop|[Ss]potify|obsidian|[Ee]lectron|gnome-disks)$/.test(cls))
            return false;
        return true;
    }
    function _keepReachable(): void {
        const titleH = (Settings.windows.titlebars ?? true) ? (Settings.windows.titleHeight ?? 34) : 0;
        const seen = {};
        for (const h of Hyprland.toplevels.values) {
            const o = h.lastIpcObject;
            if (!o || !o.floating || o.fullscreen || o.pinned || !o.mapped || !o.at || !o.size) continue;
            if (String(h.workspace?.name ?? "").startsWith("special:")) continue;
            const a = _addr(h);
            seen[a] = true;
            const mon = Hyprland.monitors.values.find(m => m.id === o.monitor);
            const mo = mon?.lastIpcObject;
            if (!mo) continue;
            const reservedTop = (mo.reserved ?? [0, 0, 0, 0])[1] ?? 0;
            const minY = Math.round(mo.y + reservedTop + (_hasTitlebar(String(o.class ?? "")) ? titleH : 0));
            const y = o.at[1];
            const still = _lastY[a] === y;
            _lastY[a] = y;
            if (y < minY && still) {
                Hyprland.dispatch(`hl.dsp.window.move({ x = ${Math.round(o.at[0])}, y = ${minY}, window = 'address:${a}' })`);
                delete _lastY[a];
            }
        }
        for (const k of Object.keys(_lastY)) if (!seen[k]) delete _lastY[k];
    }

    // Clic en un ícono del dock / Super+número: enfoca, minimiza o pasa a la siguiente ventana; si ninguna sigue
    // abierta, lanza la app de nuevo.
    function activateGroup(g: var): void {
        if (!g) return;
        if (!g.wins.length) { if (g.entry) Apps.launch(g.entry); return; }
        withLive(g.wins, live => {
            if (!live.length) {
                if (g.entry) Apps.launchFresh(g.entry);
                return;
            }
            if (live.length === 1) { root.toggle(live[0]); return; }
            const cur = live.findIndex(w => w.activated && !root.isMin(w));
            root.show(live[(cur + 1) % live.length]);
        });
    }

    function togglePin(id: string): void {
        const list = (Settings.dock.pinned ?? []).slice();
        const i = list.indexOf(id);
        if (i >= 0) list.splice(i, 1);
        else list.push(id);
        Settings.setPinned(list);
    }

    // Mueve una app de la barra a la posición «to» (índice entre todos los íconos).
    // Las fijadas van primero: si se suelta una app no fijada entre las fijadas, queda fijada ahí.
    function moveGroup(id: string, to: int): void {
        const list = (Settings.dock.pinned ?? []).slice();
        const from = list.indexOf(id);
        if (from >= 0) {
            list.splice(from, 1);
            list.splice(Math.max(0, Math.min(list.length, to)), 0, id);
        } else if (to <= list.length) {
            list.splice(Math.max(0, to), 0, id);
        } else {
            return;
        }
        Settings.setPinned(list);
    }

    function prettyId(appId: string): string {
        const raw = String(appId || "").replace(/\.desktop$/, "").trim();
        if (!raw) return "";
        let seg = raw;
        if (raw.indexOf(".") >= 0) {
            const parts = raw.split(".").filter(p => p.length > 0);
            if (parts.length > 0) {
                seg = parts[parts.length - 1];
                if (/^(client|desktop|app|main|bin|gtk|qt)$/i.test(seg) && parts.length >= 2)
                    seg = parts[parts.length - 2];
            }
        }
        seg = seg.replace(/[-_]+/g, " ").trim();
        return seg ? seg.charAt(0).toUpperCase() + seg.slice(1) : raw;
    }

    function nameFor(appId: string): string {
        if (appId === "org.quickshell") return "Personalizar";
        if (appId.startsWith("org.quickshell:")) return appId.slice(15);
        return entryFor(appId)?.name ?? prettyId(appId);
    }

    // ---------------------------------------------------------------- minimizar
    // Hyprland no minimiza: ignora la petición de Wayland (Toplevel.minimized no cambia nada). Minimizar es mover
    // la ventana a un escritorio especial oculto, recordando de dónde venía; restaurar la devuelve allí.
    readonly property string minWs: "special:minimizadas"
    property var _origin: ({})          // dirección de la ventana -> escritorio de donde salió

    function hyprOf(win: Toplevel): var {
        return win ? Hyprland.toplevels.values.find(h => h.wayland === win) ?? null : null;
    }
    function _addr(h: var): string {
        const a = String(h.address);
        return a.startsWith("0x") ? a : "0x" + a;
    }
    function isMin(win: Toplevel): bool {
        return hyprOf(win)?.workspace?.name === minWs;
    }
    function hasVisibleOn(scr: var): bool {
        void root._wsTick;
        if (!scr) return root.windows.some(w => !root.isMin(w));
        const mon = Hyprland.monitors.values.find(m => m.name === scr.name) ?? null;
        const wsName = mon?.activeWorkspace?.name ?? mon?.lastIpcObject?.activeWorkspace?.name ?? Hyprland.focusedWorkspace?.name ?? "";
        const monId = mon?.id ?? mon?.lastIpcObject?.id ?? -1;
        for (let i = 0; i < root.windows.length; i++) {
            const w = root.windows[i];
            const h = root.hyprOf(w);
            if (!h) {
                const ws = w?.screens ?? [];
                if (ws.some(s => s.name === scr.name)) return true;
                continue;
            }
            const a = root._addr(h);
            if (root._closed[a]) continue;
            const wsn = String(h.workspace?.name ?? h.lastIpcObject?.workspace?.name ?? "");
            if (wsn.startsWith("special:") || wsn === root.minWs) continue;
            if (monId >= 0 && h.lastIpcObject && h.lastIpcObject.monitor !== undefined && h.lastIpcObject.monitor !== monId)
                continue;
            if (wsName && wsn && wsn !== wsName) continue;
            return true;
        }
        return false;
    }
    function minimize(win: Toplevel): void {
        const h = hyprOf(win);
        if (!h || isMin(win)) return;
        _origin[_addr(h)] = h.workspace?.name ?? "";
        Hyprland.dispatch(`hl.dsp.window.move({ workspace = '${minWs}', window = 'address:${_addr(h)}', follow = false })`);
    }
    function minimizeActive(): void { if (active && !isMin(active)) minimize(active); }
    function restore(win: Toplevel): void {
        const h = hyprOf(win);
        if (!h) return;
        if (isMin(win)) {
            const a = _addr(h);
            const to = _origin[a] || Hyprland.focusedWorkspace?.name || "1";
            delete _origin[a];
            Hyprland.dispatch(`hl.dsp.window.move({ workspace = '${to}', window = 'address:${a}', follow = true })`);
        }
        win.activate();
    }
    // Maximizar / volver al tamaño normal (alterna).
    function toggleMax(win: Toplevel): void {
        const h = hyprOf(win);
        if (h) Hyprland.dispatch(`hl.dsp.window.fullscreen({ mode = 'maximized', window = 'address:${_addr(h)}' })`);
    }
    // La ventana propia del shell con ese título (Personalizar, Papelera…).
    function shellWindow(title: string): var {
        return windows.find(w => w.appId === "org.quickshell" && w.title === title) ?? null;
    }
    // Enfoca una ventana, devolviéndola primero si estaba minimizada.
    function show(win: Toplevel): void {
        if (isMin(win)) restore(win); else win.activate();
    }

    // Clic en la barra de tareas: si ya está activa se minimiza, si no, se enfoca (o se restaura).
    function toggle(win: Toplevel): void {
        if (win.activated && !isMin(win))
            minimize(win);
        else
            show(win);
    }

    // Super + número (como en Windows): la app en esa posición de la barra. Cerrada: se abre. Abierta: se enfoca;
    // si ya está al frente se minimiza; con varias ventanas, cada vez pasa a la siguiente.
    function activateSlot(n: int): void {
        activateGroup(groups[n - 1]);
    }

    // «Mostrar escritorio» (como el rincón de Windows): minimiza todo; otra vez, vuelve a como estaba
    property var _hidden: []
    function toggleDesktop(): void {
        const vis = ToplevelManager.toplevels.values.filter(w => !isMin(w));
        if (vis.length) {
            _hidden = vis;
            for (const w of vis) minimize(w);
        } else {
            for (const w of _hidden) { try { restore(w); } catch (e) {} }
            if (_hidden.length) _hidden[_hidden.length - 1].activate();
            _hidden = [];
        }
    }

    function logout(): void {
        Quickshell.execDetached(["sh", "-c", "loginctl terminate-session \"$XDG_SESSION_ID\""]);
    }
}
