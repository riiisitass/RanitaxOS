import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// Notificaciones: dónde aparecen los emergentes, cuánto duran, si se agrupan por app y si muestran el contenido.
// Lo consumen modules/notifications/Popups.qml y services/Notifs.qml.
ColumnLayout {
    id: page
    spacing: 16

    Group {
        title: "Notificaciones"
        help: "Los avisos emergentes que salen al llegar algo. Quedan en el historial del centro de control."
        icon: "notifications"

        OptionRow {
            title: "Posición"; icon: "picture_in_picture"
            Segmented {
                options: [{ v: "top-right", t: "Arriba der." }, { v: "top-center", t: "Arriba centro" },
                          { v: "top-left", t: "Arriba izq." }, { v: "bottom-right", t: "Abajo der." }, { v: "bottom-left", t: "Abajo izq." }]
                value: Settings.notifications.position ?? "top-right"
                onPicked: v => Settings.set("notifications", "position", v)
            }
        }
        OptionRow {
            title: "Duración"; icon: "timer"
            help: "Cuánto quedan en pantalla antes de esconderse solas."
            Slider {
                implicitWidth: 220
                from: 0.5; to: 2; step: 0.1
                value: Settings.notifications.durationFactor ?? 1
                text: "×" + _shown.toFixed(1)
                live: true
                onMoved: v => Settings.set("notifications", "durationFactor", v)
            }
        }
        OptionRow {
            title: "Agrupar por app"; icon: "layers"
            help: "Deja solo el aviso más reciente de cada app en pantalla; los demás siguen en el historial."
            Toggle { checked: Settings.notifications.group ?? true; onToggled: c => Settings.set("notifications", "group", c) }
        }
        OptionRow {
            title: "Mostrar el contenido"; icon: "subject"
            help: "Apágalo para ver solo el título y la app (más privado)."
            Toggle { checked: Settings.notifications.showPreview ?? true; onToggled: c => Settings.set("notifications", "showPreview", c) }
        }
        OptionRow {
            title: "No molestar"; icon: "do_not_disturb_on"
            help: "Silencia los emergentes; los avisos urgentes siguen apareciendo."
            Toggle { checked: Settings.notifications.dnd ?? false; onToggled: c => Settings.set("notifications", "dnd", c) }
        }
    }
}
