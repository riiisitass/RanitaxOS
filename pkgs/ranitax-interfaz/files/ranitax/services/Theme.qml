pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// Colores (Material 3) que escribe ranitax-tema, tipografía y medidas comunes.
Singleton {
    id: root

    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/ranitax"

    property var c: ({})

    // Marca de RanitaxOS en todos los estilos.
    readonly property string mark: Quickshell.shellDir + "/assets/marca-ranitax.svg"
    // Botón de inicio: silueta plana y monocroma; se tiñe con el color del texto.
    // Botón de inicio del dock: la misma ranita a color del menú de arriba (antes una silueta distinta)
    readonly property bool startMono: false
    readonly property string startMark: mark
    readonly property bool dark: (c.mode ?? (Settings.appearance?.mode ?? "dark")) !== "light"
    // Locale en español para fechas (evita «Sat 5 Dec» o «5 de December» si el entorno cae a C/en_US)
    readonly property var locale: Qt.locale().name.startsWith("es") ? Qt.locale() : Qt.locale("es_CL")
    // En QT_QUICK_BACKEND=software, MultiEffect (RoundClip) deja los elementos en blanco
    readonly property bool clipLayers: Quickshell.env("QT_QUICK_BACKEND") !== "software"

    function col(name: string, fallback: string): color {
        return c[name] ?? fallback;
    }

    // Superficies. Sobre el cristal (Atomic) son velos: claros en oscuro y oscuros en claro (un velo blanco
    // sobre un cristal claro no se ve). Al cambiar de modo, fondos, texto y acento se funden en vez de saltar.
    readonly property color veil: dark ? "white" : col("on_surface", "#1f2335")
    property color surface: col("surface", "#1a1b26")
    property color surfaceLow: Atomic.on ? alpha(veil, dark ? 0.05 : 0.04) : col("surface_container_low", "#1f2230")
    property color surfaceContainer: Atomic.on ? alpha(veil, dark ? 0.07 : 0.06) : col("surface_container", "#24283b")
    property color surfaceHigh: Atomic.on ? alpha(veil, dark ? 0.10 : 0.09) : col("surface_container_high", "#2a2f45")
    property color surfaceHighest: Atomic.on ? alpha(veil, dark ? 0.17 : 0.14) : col("surface_container_highest", "#343b56")
    // Cristal: borde especular de 1 px (todo el contorno y un brillo más fuerte arriba) para que las tarjetas se
    // recorten como vidrio sobre cualquier fondo, y relleno sólido de lo encendido (un velo verde se perdía)
    readonly property color glassRim: Qt.rgba(1, 1, 1, dark ? 0.13 : 0.55)
    readonly property color glassRimTop: Qt.rgba(1, 1, 1, dark ? 0.42 : 0.9)
    readonly property color activeFill: Atomic.on ? primary : primaryContainer
    readonly property color activeFg: Atomic.on ? primaryFg : primaryContainerFg
    property color fg: col("on_surface", "#c0caf5")
    property color fgMuted: col("on_surface_variant", "#a9b1d6")
    property color outline: col("outline", "#565f89")
    property color outlineVariant: col("outline_variant", "#2f344d")
    Behavior on surface { ColorAnimation { duration: root.animPanel } }
    Behavior on surfaceLow { ColorAnimation { duration: root.animPanel } }
    Behavior on surfaceContainer { ColorAnimation { duration: root.animPanel } }
    Behavior on surfaceHigh { ColorAnimation { duration: root.animPanel } }
    Behavior on surfaceHighest { ColorAnimation { duration: root.animPanel } }
    Behavior on fg { ColorAnimation { duration: root.animPanel } }
    Behavior on fgMuted { ColorAnimation { duration: root.animPanel } }
    Behavior on outline { ColorAnimation { duration: root.animPanel } }
    Behavior on outlineVariant { ColorAnimation { duration: root.animPanel } }
    readonly property color scrim: col("scrim", "#000000")

    // Acentos
    property color primary: col("primary", "#84b98e")
    property color primaryFg: col("on_primary", "#1a1b26")
    Behavior on primary { ColorAnimation { duration: root.animPanel } }
    Behavior on primaryFg { ColorAnimation { duration: root.animPanel } }
    readonly property color primaryContainer: Atomic.on ? alpha(col("primary_container", "#5f8a39"), 0.62) : col("primary_container", "#3d5e3a")
    readonly property color primaryContainerFg: col("on_primary_container", "#eef2ff")
    readonly property color secondaryContainer: col("secondary_container", "#2f344d")
    readonly property color secondaryContainerFg: col("on_secondary_container", "#c0caf5")
    readonly property color tertiary: col("tertiary", "#e0af68")
    readonly property color error: col("error", "#f7768e")
    // botones de ventana (cerrar, minimizar, maximizar) y confirmación (desbloqueo correcto)
    readonly property color winClose: "#FF5F57"
    readonly property color winMin: "#FEBC2E"
    readonly property color winMax: "#28C840"
    readonly property color success: "#3DDC84"
    readonly property color errorFg: col("on_error", "#1a1b26")

    // Degradado de acento (líneas de brillo, barras de progreso, orbes del bloqueo) tomado de la
    // paleta del estilo: verde rana → azul de charca → salvia clara. Los nombres se conservan.
    readonly property color brandCyan: primary
    readonly property color brandIndigo: col("secondary", "#7aa2f7")
    readonly property color brandViolet: col("primary_fixed", "#b6dcbc")

    // Tipografía
    // Serpantium usa letra monoespaciada en todo el escritorio
    readonly property bool serp: Settings.ui.shell === "serpantium"
    readonly property string font: serp ? "JetBrainsMono Nerd Font" : "Inter"
    readonly property string iconFont: "Material Symbols Rounded"
    readonly property real textScale: Settings.appearance?.textScale ?? 1.0
    readonly property int textSmall: Math.round(12 * textScale)
    readonly property int textNormal: Math.round(14 * textScale)
    readonly property int textLarge: Math.round(17 * textScale)
    readonly property int textTitle: Math.round(22 * textScale)

    // Formas
    readonly property string corners: Settings.windows?.corners ?? "soft"
    readonly property int radiusSmall: corners === "sharp" ? 6 : (corners === "round" ? 14 : 10)
    readonly property int radius: corners === "sharp" ? 10 : (corners === "round" ? 20 : 16)
    readonly property int radiusLarge: corners === "sharp" ? 14 : (corners === "round" ? 28 : 24)
    readonly property int gap: 10
    // Píldoras de la barra superior (grupos continuos de tramos): radio según las esquinas elegidas.
    // Con «redondeadas» la píldora es una cápsula, como la isla.
    readonly property int barRadius: corners === "sharp" ? 8 : (corners === "round" ? 20 : 14)
    // Alto de esas píldoras: crece con la densidad «espaciosa», nunca baja de 40 (tramos de 36 px clicables)
    readonly property int barPillHeight: 40 + Math.max(0, Math.round(barDensityPad / 2))
    // Tamaño de la barra de tareas (Personalizar): pequeño / mediano / grande
    readonly property real dockScale: Settings.dock?.size === "small" ? 0.92 : (Settings.dock?.size === "large" ? 1.28 : 1.12)
    readonly property real panelOpacity: Settings.appearance?.panelOpacity ?? 0.86
    // Efecto vidrio: opacidad de cada parte (bar, dock, panels); sin vidrio, casi opaca
    // Color del vidrio de barras y paneles (Personalizar → Fondo y colores): neutro, el acento o uno propio
    readonly property string glassTint: Settings.appearance?.glassTint ?? ""
    readonly property color panelBase: {
        if (!glassTint) return surface;
        const t = glassTint === "accent" ? primary : glassTint;
        return Qt.tint(surface, alpha(t, dark ? 0.22 : 0.16));
    }
    function glassOpacity(kind: string): real {
        if (Atomic.on) return 0;        // Atomic: el cristal (Glass) es el fondo
        return (Settings.appearance?.glass?.[kind] ?? true) ? panelOpacity : 0.97;
    }

    // Animaciones
    readonly property string animations: Settings.windows?.animations ?? "normal"
    readonly property real animMult: animations === "none" ? 0 : (animations === "fast" ? 0.7 : (animations === "smooth" ? 1.4 : 1.0))
    // Escala única de duraciones (ms), todas atenuadas por la preferencia del usuario (animMult):
    //   animFast  → microinteracciones (hover, escala de un chip)
    //   anim      → transiciones normales (reacomodos, cierres)
    //   animSlow  → aperturas destacadas (widgets que «caen», énfasis)
    //   animPanel → apertura/ventana de salida de los paneles perezosos (control, serpantium, LazyPanel)
    readonly property int animFast: Math.round(120 * animMult)
    readonly property int anim: Math.round(200 * animMult)
    readonly property int animSlow: Math.round(340 * animMult)
    readonly property int animPanel: Math.round(380 * animMult)
    // curva al abrir menús y paneles: con «rebote» se pasa un poco y vuelve, como en iPhone
    readonly property int easeOpen: (Settings.windows?.bounce ?? true) && animMult > 0 ? Easing.OutBack : Easing.OutCubic
    // Curva «resorte» reutilizable (back-out) para NumberAnimation/Behavior que quieran el mismo
    // rebote que easeOpen pero con spline afinada. Uso:
    //   NumberAnimation { easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.springBezier }
    // Con «rebote» desactivado o sin animaciones cae a una curva suave sin sobrepaso.
    readonly property var springBezier: (Settings.windows?.bounce ?? true) && animMult > 0
        ? [0.34, 1.56, 0.64, 1.0, 1.0, 1.0]
        : [0.33, 1.0, 0.68, 1.0, 1.0, 1.0]
    // claridad del cristal (Atomic) de las píldoras de la barra
    readonly property real glassClarity: Math.max(0.5, Math.min(1, Settings.appearance?.glassClarity ?? 0.84))
    // densidad de la barra de tareas (Personalizar → Barra): relleno vertical extra alrededor del contenido
    readonly property int barDensityPad: ({ compact: -6, normal: 0, spacious: 8 })[Settings.appearance?.barDensity ?? "normal"] ?? 0

    function alpha(base: color, a: real): color {
        return Qt.rgba(base.r, base.g, base.b, a);
    }

    FileView {
        path: root.stateDir + "/colors.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                root.c = JSON.parse(text());
            } catch (e) {
                console.warn("Theme: colors.json inválido:", e);
            }
        }
    }
}
