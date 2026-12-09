import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// Widgets del escritorio: una tarjeta por widget activo para ajustar su tamaño, opacidad, estilo de
// tarjeta, acento y formato. Los campos se guardan por instancia en Settings.appearance.desktopWidgets
// y los consume modules/desktop/DesktopWidget.qml al instante. Se agregan/quitan desde Escritorio.
ColumnLayout {
    id: page
    spacing: 16

    readonly property var list: Settings.appearance.desktopWidgets ?? []
    readonly property var meta: ({
        clock: { t: "Reloj", i: "schedule" }, weather: { t: "Clima", i: "partly_cloudy_day" },
        notes: { t: "Notas rápidas", i: "sticky_note_2" }, sysmon: { t: "Uso del PC", i: "monitoring" },
        battery: { t: "Batería y Bluetooth", i: "battery_charging_full" }, media: { t: "Música", i: "music_note" },
        calendar: { t: "Calendario", i: "calendar_month" }, apps: { t: "Apps favoritas", i: "apps" }
    })
    // acentos curados (el primero es Jade Ranita, la identidad de RanitaxOS)
    readonly property var accentDots: [
        { c: "#84B98E", n: "Jade Ranita" }, { c: "#4FD8FF", n: "Charca" }, { c: "#FFB547", n: "Ámbar" },
        { c: "#FF4F7B", n: "Coral" }, { c: "#B14DFF", n: "Lila" }, { c: "#6A5CFF", n: "Índigo" }
    ]

    // Guarda campos de un widget concreto (mismo mecanismo que DesktopWidget.save).
    function edit(id: string, fields: var): void {
        Settings.set("appearance", "desktopWidgets", page.list.map(o => o.id === id ? Object.assign({}, o, fields) : o));
    }

    // ------------------------------------------------------------ sin widgets
    Group {
        visible: page.list.length === 0
        title: "Aún no hay widgets"
        help: "Agrega un reloj, el clima, notas, el uso del PC o la batería desde «Escritorio» y aquí podrás ajustar cada uno."
        icon: "widgets"
        PillButton {
            text: "Ir a Escritorio"
            icon: "desktop_windows"
            onClicked: Shell.personalizePage("desktop")
        }
    }

    // ------------------------------------------------------------ una tarjeta por widget
    Repeater {
        model: page.list
        Group {
            id: wgroup
            required property var modelData
            readonly property string wid: modelData.id ?? ""
            readonly property string wtype: modelData.type ?? ""
            readonly property bool isClock: wtype === "clock"
            Layout.fillWidth: true
            title: (page.meta[wtype]?.t ?? "Widget")
            icon: (page.meta[wtype]?.i ?? "widgets")

            // tamaño (el reloj tiene un paso extra «enorme»)
            OptionRow {
                title: "Tamaño"
                Segmented {
                    options: wgroup.isClock
                        ? [{ v: "s", t: "Pequeño" }, { v: "m", t: "Normal" }, { v: "l", t: "Grande" }, { v: "xl", t: "Enorme" }]
                        : [{ v: "s", t: "Pequeño" }, { v: "m", t: "Normal" }, { v: "l", t: "Grande" }]
                    value: wgroup.modelData.size ?? "m"
                    onPicked: v => page.edit(wgroup.wid, { size: v })
                }
            }

            // estilo de tarjeta (el reloj siempre va sin fondo)
            OptionRow {
                visible: !wgroup.isClock
                title: "Estilo de tarjeta"
                Segmented {
                    options: [{ v: "glass", t: "Vidrio" }, { v: "solid", t: "Sólido" }, { v: "none", t: "Sin fondo" }]
                    value: wgroup.modelData.cardStyle ?? "glass"
                    onPicked: v => page.edit(wgroup.wid, { cardStyle: v })
                }
            }
            OptionRow {
                visible: !wgroup.isClock && (wgroup.modelData.cardStyle ?? "glass") !== "none"
                title: "Opacidad"
                help: "Más bajo = más transparente."
                Slider {
                    implicitWidth: 220
                    from: 0.3; to: 1; step: 0.02
                    value: wgroup.modelData.opacity ?? 1
                    text: Math.round(_shown * 100) + " %"
                    live: true
                    onMoved: v => page.edit(wgroup.wid, { opacity: v })
                }
            }

            // acento propio del widget
            OptionRow {
                title: "Acento"
                help: "El color de los íconos y las barras de este widget."
                Flow {
                    Layout.fillWidth: true
                    spacing: 8
                    // el del sistema
                    Rectangle {
                        id: sysChip
                        readonly property bool on: !/^#[0-9a-fA-F]{6}$/.test(wgroup.modelData.accent ?? "")
                        width: sysRow.implicitWidth + 22; height: 36; radius: 18
                        color: on ? Theme.primaryContainer : sysArea.containsMouse ? Theme.surfaceHighest : Theme.surfaceHigh
                        border.width: on ? 0 : 1; border.color: Theme.alpha(Theme.fg, 0.1)
                        Behavior on color { ColorAnimation { duration: Theme.animFast } }
                        Row {
                            id: sysRow
                            anchors.centerIn: parent; spacing: 6
                            Icon { anchors.verticalCenter: parent.verticalCenter; text: "palette"; size: 16; color: sysChip.on ? Theme.primaryContainerFg : Theme.primary }
                            Txt { anchors.verticalCenter: parent.verticalCenter; text: "Del sistema"; font.pixelSize: Theme.textSmall + 1; font.weight: Font.DemiBold; color: sysChip.on ? Theme.primaryContainerFg : Theme.fg }
                        }
                        MouseArea { id: sysArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.edit(wgroup.wid, { accent: "accent" }) }
                    }
                    Repeater {
                        model: page.accentDots
                        Rectangle {
                            id: dot
                            required property var modelData
                            readonly property bool on: String(wgroup.modelData.accent ?? "").toUpperCase() === modelData.c.toUpperCase()
                            width: 36; height: 36; radius: 18
                            color: "transparent"
                            border.width: on ? 3 : 0; border.color: Theme.fg
                            Rectangle {
                                anchors.centerIn: parent
                                width: dot.on ? 26 : dotArea.containsMouse ? 32 : 30
                                height: width; radius: width / 2
                                color: dot.modelData.c
                                Behavior on width { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutBack } }
                                Icon { anchors.centerIn: parent; visible: dot.on; text: "check"; size: 15; color: "white" }
                            }
                            MouseArea { id: dotArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.edit(wgroup.wid, { accent: dot.modelData.c }) }
                        }
                    }
                }
            }

            // -------- reloj: estilo, letra, color de la hora
            OptionRow {
                visible: wgroup.isClock
                title: "Estilo"
                Segmented {
                    options: [{ v: "bloqueo", t: "Grande" }, { v: "fino", t: "Fino" }]
                    value: wgroup.modelData.style ?? "bloqueo"
                    onPicked: v => page.edit(wgroup.wid, { style: v })
                }
            }
            OptionRow {
                visible: wgroup.isClock
                title: "Letra"
                Segmented {
                    options: [{ v: "", t: "Moderna" }, { v: "mono", t: "Mono" }, { v: "clasica", t: "Clásica" }]
                    value: wgroup.modelData.font ?? ""
                    onPicked: v => page.edit(wgroup.wid, { font: v })
                }
            }
            OptionRow {
                visible: wgroup.isClock
                title: "Color de la hora"
                Segmented {
                    options: [{ v: "accent", t: "Acento" }, { v: "white", t: "Blanco" }]
                    value: wgroup.modelData.color ?? "accent"
                    onPicked: v => page.edit(wgroup.wid, { color: v })
                }
            }
            OptionRow {
                visible: wgroup.isClock
                title: "Mostrar la fecha"
                Toggle {
                    checked: wgroup.modelData.showDate ?? true
                    onToggled: c => page.edit(wgroup.wid, { showDate: c })
                }
            }

            // -------- clima: unidad
            OptionRow {
                visible: wgroup.wtype === "weather"
                title: "Unidad"
                Segmented {
                    options: [{ v: "c", t: "°C" }, { v: "f", t: "°F" }]
                    value: wgroup.modelData.unit ?? "c"
                    onPicked: v => page.edit(wgroup.wid, { unit: v })
                }
            }
        }
    }
}
