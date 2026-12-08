import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// Indicador en pantalla (OSD): la píldora que aparece al cambiar el volumen o el brillo.
// Lo consume modules/osd/Osd.qml.
ColumnLayout {
    id: page
    spacing: 16

    Group {
        title: "Indicador en pantalla"
        help: "La píldora que muestra el volumen y el brillo al cambiarlos."
        icon: "tune"

        OptionRow {
            title: "Posición"; icon: "swap_vert"
            Segmented {
                options: [{ v: "bottom", t: "Abajo" }, { v: "center", t: "Al centro" }, { v: "top", t: "Arriba" }]
                value: Settings.osd.position ?? "bottom"
                onPicked: v => Settings.set("osd", "position", v)
            }
        }
        OptionRow {
            title: "Al cambiar el volumen"; icon: "volume_up"
            Toggle { checked: Settings.osd.volume ?? true; onToggled: c => Settings.set("osd", "volume", c) }
        }
        OptionRow {
            title: "Al cambiar el brillo"; icon: "brightness_6"
            Toggle { checked: Settings.osd.brightness ?? true; onToggled: c => Settings.set("osd", "brightness", c) }
        }
        OptionRow {
            title: "Al silenciar el micrófono"; icon: "mic_off"
            Toggle { checked: Settings.osd.mic ?? true; onToggled: c => Settings.set("osd", "mic", c) }
        }
    }
}
