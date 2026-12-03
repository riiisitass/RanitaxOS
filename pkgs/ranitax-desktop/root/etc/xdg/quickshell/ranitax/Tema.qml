pragma Singleton
// RanitaxOS "Charca": colores, letras, radios y tiempos de animación de toda la interfaz.
// Solo colores de la paleta (tests/config/palette-check.py); las transparencias se hacen con alfa().
import QtQuick
import Quickshell

Singleton {
    readonly property color fondo: "#1a1b26"
    readonly property color superficie: "#24283b"
    readonly property color superficie2: "#2f344d"
    readonly property color tenue: "#565f89"
    readonly property color texto2: "#a9b1d6"
    readonly property color texto: "#c0caf5"
    readonly property color blanco: "#eef2ff"
    readonly property color verde: "#9ece6a"
    readonly property color verdeClaro: "#b2e07f"
    readonly property color verdeMedio: "#8ec45a"
    readonly property color verdePalido: "#c3e894"
    readonly property color verdeOscuro: "#5f8a39"
    readonly property color azul: "#7aa2f7"
    readonly property color ambar: "#e0af68"
    readonly property color rojo: "#f7768e"

    function alfa(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    // Vidrio: fondo de las piezas flotantes (Hyprland les pone desenfoque por detrás).
    readonly property color vidrio: alfa(fondo, 0.80)
    readonly property color vidrioFuerte: alfa(fondo, 0.92)
    readonly property color borde: alfa(blanco, 0.07)
    readonly property color resalte: alfa(texto, 0.08)

    readonly property string fuente: "Inter"
    readonly property string iconos: "JetBrainsMono Nerd Font"

    readonly property int radio: 22
    readonly property int radioMedio: 16
    readonly property int radioChico: 12

    readonly property int anim: 200
    readonly property int animLarga: 360
}
