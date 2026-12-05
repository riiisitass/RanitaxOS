pragma Singleton

import QtQuick
import Quickshell
import qs.services

// Serpantium: la segunda forma de Quantum Shell (se elige en la bienvenida o en
// Personalizar → Estilos). Barra de píldoras arriba, paneles que bajan desde ella,
// letra monoespaciada y tonos rosados. Inspirado en Serpantinum de ilyamiro.
Singleton {
    id: root

    readonly property bool on: Settings.ui.shell === "serpantium"

    // Paleta del modo Compacto: alineada a RanitaxOS (Tokyo Night + verde salvia)
    readonly property color bg: "#1a1b26"
    readonly property color card: "#24283b"
    readonly property color cardHi: "#2f344d"
    readonly property color pill: Qt.rgba(0.10, 0.11, 0.15, 0.90)
    readonly property color line: Qt.rgba(0.75, 0.79, 0.96, 0.10)
    readonly property color pink: Theme.primary
    readonly property color pinkSoft: Theme.alpha(Theme.primary, 0.16)
    readonly property color pinkFg: Theme.primaryFg
    readonly property color fg: "#c0caf5"
    readonly property color muted: "#a9b1d6"
    readonly property string font: "JetBrains Mono"
    readonly property string wallpaper: (Quickshell.env("RANITAX_WALLPAPERS") || "/usr/share/backgrounds/ranitax") + "/noche.png"

    // «viernes 30 de octubre» → «Viernes 30 de octubre»
    function cap(t: string): string { return t.length ? t.charAt(0).toUpperCase() + t.slice(1) : t; }

    // Panel abierto bajo la barra: "" | "media" | "clock" | "control"
    property string panel: ""
    function toggle(name: string): void {
        panel = panel === name ? "" : name;
        if (panel !== "") {
            Shell.launcherOpen = false;
            Shell.sessionOpen = false;
        }
    }

    // Elegir la forma del shell.
    //  - keepLook: la persona ya eligió colores (paso 2 de la bienvenida): se respetan.
    //  - keepWallpaper: el fondo no se toca (en la bienvenida siempre: el fondo que eligió,
    //    en el paso 1 o en el 2, se queda). Desde Personalizar, Serpantium trae su fondo rosado.
    // Al volver a Caelestial se recupera lo que tenías antes.
    function choose(id: string, keepLook: bool, keepWallpaper: bool): void {
        if (id === Settings.ui.shell) return;
        const a = Settings.appearance;
        // todo en una sola escritura: dos seguidas se pisaban al recargar el archivo
        if (id === "serpantium") {
            Settings.ui.before = { wallpaper: a.wallpaper, accent: a.accent, dynamicColors: a.dynamicColors, mode: a.mode };
            const look = {};
            if (!keepLook) Object.assign(look, { mode: "dark", dynamicColors: false, accent: a.accent || Settings.defaults.appearance.accent });
            if (!keepWallpaper && String(a.wallpaper).indexOf(Settings.sysWalls + "/") === 0) look.wallpaper = root.wallpaper;
            Settings.setMany(Object.keys(look).length ? { appearance: look, ui: { shell: id } } : { ui: { shell: id } });
        } else {
            const b = Settings.ui.before ?? {};
            const back = { accent: b.accent ?? Settings.defaults.appearance.accent, dynamicColors: b.dynamicColors ?? false, mode: b.mode ?? "dark" };
            // si el fondo de ahora no es el rosado de Serpantium, lo eligió la persona: se queda
            if (a.wallpaper === root.wallpaper) back.wallpaper = b.wallpaper ?? Settings.neutralWall;
            Settings.setMany({ appearance: back, ui: { shell: id } });
        }
        panel = "";
    }
}
