import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// Escritorio: íconos (carpeta Escritorio + Papelera) como en Windows.
ColumnLayout {
    id: page
    spacing: 16

    Group {
        title: "Íconos en el escritorio"
        help: "Lo que hay en tu carpeta Escritorio y la Papelera. Doble clic para abrir, arrastra para moverlos y clic derecho para más opciones."
        icon: "desktop_windows"
        OptionRow {
            title: "Mostrar los íconos"
            Toggle { checked: Settings.appearance.desktopIcons ?? true; onToggled: c => Settings.set("appearance", "desktopIcons", c) }
        }
        OptionRow {
            title: "Anclar una app"
            help: "En el menú Inicio, clic derecho sobre la app → «Anclar al escritorio»."
            PillButton { text: "Abrir el menú Inicio"; icon: "grid_view"; onClicked: Shell.toggleLauncher(false) }
        }
        RowLayout {
            spacing: 10
            PillButton { text: "Abrir la carpeta Escritorio"; icon: "folder_open"; onClicked: Desktop.open(Desktop.dir, false) }
            PillButton { text: "Ordenar los íconos"; icon: "grid_on"; onClicked: Desktop.resetPositions() }
        }
    }

    // widgets del escritorio (modules/desktop/DesktopWidget.qml)
    Group {
        id: wg
        title: "Widgets"
        help: "Reloj, clima, notas, uso del PC y batería sobre tu fondo. Arrástralos para moverlos y quítalos con la «×» al pasar el mouse."
        icon: "widgets"
        readonly property var list: Settings.appearance.desktopWidgets ?? []
        function count(type) { return list.filter(o => o.type === type).length; }
        Repeater {
            model: [{ type: "clock", i: "schedule", t: "Reloj" }, { type: "weather", i: "partly_cloudy_day", t: "Clima" },
                    { type: "notes", i: "sticky_note_2", t: "Notas rápidas" }, { type: "sysmon", i: "monitoring", t: "Uso del PC" },
                    { type: "battery", i: "battery_charging_full", t: "Batería y Bluetooth" },
                    { type: "mascota", i: "pets", t: "Ranita viva" }]
            OptionRow {
                id: wr
                required property var modelData
                required property int index
                title: modelData.t
                icon: modelData.i
                help: wg.count(modelData.type) > 0 ? "En tu escritorio" : ""
                PillButton {
                    text: wg.count(wr.modelData.type) > 0 ? "Quitar" : "Agregar"
                    icon: wg.count(wr.modelData.type) > 0 ? "remove" : "add"
                    onClicked: {
                        const l = wg.list;
                        if (wg.count(wr.modelData.type) > 0)
                            Settings.set("appearance", "desktopWidgets", l.filter(o => o.type !== wr.modelData.type));
                        else
                            Settings.set("appearance", "desktopWidgets", l.concat([{ id: wr.modelData.type + Date.now(), type: wr.modelData.type,
                                                                                     x: 0.96, y: Math.min(0.86, 0.06 + 0.2 * wr.index), text: "" }]));
                    }
                }
            }
        }
    }
}
