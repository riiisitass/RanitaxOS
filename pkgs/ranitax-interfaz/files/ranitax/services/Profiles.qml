pragma Singleton

import QtQuick
import Quickshell

// Perfiles: «¿para qué usas tu PC?». Un perfil es qué tipo de PC es (se elige una vez, en la bienvenida o en
// Personalizar → Perfil); no confundir con los Modos (lo que haces ahora) ni con los Estilos (cómo se ve).
// Aplicar un perfil pone su estilo y ajusta lo que el estilo no cubre (animaciones, widgets del escritorio) e
// instala las apps que falten con ranitax-perfil (en una terminal, para ver el avance; nunca en la sesión en vivo).
// Idea tomada de Quantum Linux 2.0 (GPL-3.0-or-later, ver CREDITOS.md).
Singleton {
    id: root

    readonly property string current: Settings.ui.profile ?? ""

    readonly property var list: [
        { id: "work", name: "Trabajo y estudio", tag: "Liviano", icon: "work", welcome: "windows",
          desc: "Sin distracciones, para clases, tareas y oficina.",
          items: ["Barra clásica y animaciones rápidas", "Modo Concentración a un clic", "LibreOffice y Thunderbird"],
          style: "clasico", values: { appearance: { panelOpacity: 0.95 }, layout: { style: "single" },
                                      dock: { floating: false, align: "left" }, windows: { corners: "sharp", animations: "fast" } },
          widgets: false },
        { id: "gaming", name: "Gaming", tag: "Máximo rendimiento", icon: "sports_esports", welcome: "",
          desc: "Todo listo para jugar, con menos efectos y más FPS.",
          items: ["Steam a mano en la barra", "GameMode y MangoHud", "Oscuro, sin desenfoque"],
          style: "gamer", values: { appearance: { mode: "dark", panelOpacity: 0.95, blur: false }, dock: { size: "small" },
                                    windows: { corners: "sharp", animations: "fast", openAnimation: "fire" } },
          widgets: false },
        { id: "full", name: "Completo", tag: "Recomendado", icon: "auto_awesome", welcome: "ranitax",
          desc: "El escritorio de la casa, con widgets y todas las opciones.",
          items: ["Reloj y clima en el escritorio", "Animaciones suaves", "Todo para personalizar"],
          style: "ranitax", values: null, widgets: true },
    ]
    function get(id: string): var { return list.find(p => p.id === id) ?? null; }

    // El aspecto: el mismo estilo de un clic de Personalizar
    function applyLook(id: string): void {
        const p = get(id);
        if (!p) return;
        Settings.applyStyle(p.style, p.values ?? Settings.ranitaxStyle);
    }

    // Lo que el estilo no cubre. withApps: instalar las apps que faltan (no en la sesión en vivo).
    function applyExtras(id: string, withApps: bool): void {
        const p = get(id);
        if (!p) return;
        const ch = { ui: { profile: id } };
        if (p.widgets && (Settings.appearance.desktopWidgets ?? []).length === 0)
            ch.appearance = { desktopWidgets: [
                { id: "clock1", type: "clock", x: 0.5, y: 0.06, text: "" },
                { id: "weather1", type: "weather", x: 0.97, y: 0.06, text: "" }] };
        Settings.setMany(ch);
        if (id === "gaming") {
            const pins = Settings.dock.pinned ?? [];
            if (!pins.includes("steam")) Settings.setPinned(pins.concat(["steam"]));
        }
        if (withApps && !Shell.live) Quickshell.execDetached(["ranitax-perfil", "apps", id]);
    }

    // Personalizar → Perfil: el estilo y los extras de una vez
    function apply(id: string): void {
        if (!get(id)) return;
        applyLook(id);
        applyExtras(id, true);
    }
}
