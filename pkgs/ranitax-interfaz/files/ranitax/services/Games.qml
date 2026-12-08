pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Modo consola: biblioteca de juegos (ranitax-juegos) y mando (ranitax-mando).
// Con la consola apagada en Personalizar no corre ningún proceso: ni la lista ni el lector del mando.
Singleton {
    id: root

    property var games: []              // { id, source, name, art, ref }
    property bool loading: false
    property int controllers: 0         // mandos conectados (lo dice ranitax-mando)
    property bool evdevMissing: false   // falta python-evdev: la consola sigue con teclado y mouse
    signal action(string name)          // arriba, abajo, a, b, lb, rb, start, inicio…

    readonly property var sources: [
        { id: "all", t: "Todos" }, { id: "steam", t: "Steam" }, { id: "lutris", t: "Lutris" },
        { id: "heroic", t: "Heroic" }, { id: "nativo", t: "Nativos" }, { id: "lanzador", t: "Lanzadores" }
    ]
    // fuentes con al menos un juego (las vacías no se muestran como filtro)
    readonly property var activeSources: sources.filter(s => s.id === "all" || games.some(g => g.source === s.id))
    function filtered(source: string): var {
        return source === "all" ? games : games.filter(g => g.source === source);
    }
    function sourceName(id: string): string {
        return (sources.find(s => s.id === id) ?? { t: id }).t;
    }

    function refresh(): void {
        if (lister.running) return;
        loading = true;
        lister._rows = [];
        lister.running = true;
    }
    function launch(g): void {
        if (!g) return;
        const args = ["ranitax-juegos", "lanzar", g.source, g.ref];
        if (Settings.gaming.mangohud) args.push("--mangohud");
        if (Settings.gaming.gamescope) args.push("--gamescope");
        Quickshell.execDetached(args);
        Sounds.play("click");
    }

    Process {
        id: lister
        property var _rows: []
        command: ["ranitax-juegos", "lista"]
        stdout: SplitParser {
            onRead: line => {
                const c = line.split("\t");
                if (c.length === 5) lister._rows.push({ id: c[0], source: c[1], name: c[2], art: c[3], ref: c[4] });
            }
        }
        onExited: {
            root.games = lister._rows;
            root.loading = false;
        }
    }

    // Lector del mando: completo con la capa a la vista; con la capa cerrada, solo el botón central
    // (y solo si el usuario quiere que abra la consola). Apagada la consola, ninguno corre.
    component Pad: Process {
        command: ["ranitax-mando"]
        stdout: SplitParser {
            onRead: line => {
                if (line === "sin-evdev") { root.evdevMissing = true; return; }
                if (line.startsWith("mandos ")) { root.controllers = parseInt(line.slice(7)) || 0; return; }
                if (line === "inicio") Shell.guidePressed();
                else root.action(line);
            }
        }
    }
    Pad {
        running: Settings.gaming.consoleMode && Shell.consoleOpen && !root.evdevMissing
    }
    Pad {
        command: ["ranitax-mando", "--solo-inicio"]
        running: Settings.gaming.consoleMode && !Shell.consoleOpen && Settings.gaming.guideOpens && !root.evdevMissing
    }
}
