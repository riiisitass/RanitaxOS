pragma Singleton

import QtQuick
import Quickshell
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
        return DesktopEntries.heuristicLookup(aliases[appId] ?? appId);
    }
    // Las ventanas propias del shell (Personalizar) llegan como «org.quickshell».
    function iconFor(appId: string): string {
        if (appId === "org.quickshell") return "ranitax-personalize";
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
            const e = root.entryFor(w.appId);
            const id = e?.id ?? w.appId;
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
        target: Settings.dock
        function onPinnedChanged(): void { root.updateGroups(); }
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

    function nameFor(appId: string): string {
        if (appId === "org.quickshell") return "Personalizar";
        return entryFor(appId)?.name ?? appId;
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
    function minimize(win: Toplevel): void {
        const h = hyprOf(win);
        if (!h || isMin(win)) return;
        _origin[_addr(h)] = h.workspace?.name ?? "";
        Hyprland.dispatch(`hl.dsp.window.move({ workspace = '${minWs}', window = 'address:${_addr(h)}', follow = false })`);
    }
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
        const g = groups[n - 1];
        if (!g) return;
        const wins = g.wins;
        if (!wins.length) {
            if (g.entry) Apps.launch(g.entry);
            return;
        }
        if (wins.length === 1) { toggle(wins[0]); return; }
        const cur = wins.findIndex(w => w.activated && !isMin(w));
        const next = wins[(cur + 1) % wins.length];
        show(next);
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
