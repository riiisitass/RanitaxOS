import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// Menú Inicio: cómo y por dónde sale el menú de apps, y las apps que quitaste de él.
// Idea tomada de Quantum Linux 2.0 (GPL-3.0-or-later, ver CREDITOS.md).
ColumnLayout {
    id: page
    spacing: 24

    Group {
        visible: Serp.on
        OptionRow {
            title: "El modo Compacto usa su propio menú"
            help: "Cambia la forma del escritorio en Estilos para elegir otro estilo de menú."
            icon: "info"
        }
    }

    // ------------------------------------------------------------ estilo del menú
    Group {
        visible: !Serp.on
        title: "Estilo del menú"
        GridLayout {
            Layout.fillWidth: true
            columns: page.width > 640 ? 3 : 2
            columnSpacing: 12; rowSpacing: 12
            Repeater {
                model: [
                    { v: "center", t: "Tarjeta", h: "Una tarjeta al centro, sobre la barra." },
                    { v: "corner", t: "Desde la esquina", h: "Sale desde la esquina, como Windows 10." },
                    { v: "full", t: "Pantalla completa", h: "Todas tus apps en grande." }
                ]
                ChoiceCard {
                    id: lc
                    required property var modelData
                    Layout.fillWidth: true
                    title: modelData.t; help: modelData.h
                    previewHeight: 88
                    selected: (Settings.layout.launcher || "center") === modelData.v
                    onClicked: Settings.set("layout", "launcher", modelData.v)
                    // dibujo: pantalla con la barra y el menú en su lugar
                    Rectangle {
                        id: scr
                        anchors.fill: parent
                        radius: Theme.radius
                        clip: true
                        color: Theme.alpha(Theme.primary, 0.14)
                        readonly property string v: lc.modelData.v
                        readonly property color ink: lc.selected ? Theme.primary : Theme.alpha(Theme.primary, 0.6)
                        // barra de tareas
                        Rectangle { visible: scr.v !== "full"; x: 8; width: parent.width - 16; height: 8; y: parent.height - 12; radius: 4; color: Theme.alpha(Theme.fg, 0.25) }
                        // el menú
                        Rectangle {
                            readonly property rect r: ({
                                center: Qt.rect(0.3, 0.2, 0.4, 0.6),
                                corner: Qt.rect(0.03, 0.16, 0.36, 0.66),
                                full: Qt.rect(0, 0, 1, 1)
                            })[scr.v]
                            x: r.x * scr.width; y: r.y * scr.height; width: r.width * scr.width; height: r.height * scr.height
                            radius: scr.v === "full" ? 0 : 4
                            color: scr.v === "full" ? Theme.alpha(Theme.surface, 0.55) : Theme.alpha(Theme.surface, 0.95)
                            border.width: scr.v === "full" ? 0 : 1; border.color: scr.ink
                            // buscador
                            Rectangle {
                                x: scr.v === "full" ? parent.width * 0.3 : 4
                                width: scr.v === "full" ? parent.width * 0.4 : parent.width - 8
                                y: scr.v === "full" ? 8 : 4; height: 4; radius: 2; color: scr.ink
                            }
                            // apps
                            Grid {
                                x: scr.v === "full" ? parent.width * 0.2 : 4; y: scr.v === "full" ? 20 : 12
                                columns: scr.v === "full" ? 8 : 4
                                spacing: 4
                                Repeater {
                                    model: scr.v === "full" ? 16 : 8
                                    Rectangle { width: scr.v === "full" ? 8 : 4; height: width; radius: 2; color: Theme.alpha(Theme.fg, 0.45) }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Group {
        visible: !Serp.on
        title: "Atajo"
        OptionRow {
            title: "Abrir el menú"
            help: "También con el botón Inicio de la barra. Si no encuentra lo que buscas, te ofrece buscarlo en Ranitax Store."
            icon: "keyboard"
            Txt { text: "Tecla Super"; color: Theme.fgMuted; font.weight: Font.DemiBold; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
        }
    }

    Group {
        visible: Apps.hidden.length > 0
        title: "Apps quitadas del menú"
        OptionRow {
            title: Apps.hidden.length === 1 ? "1 app no aparece en el menú" : Apps.hidden.length + " apps no aparecen en el menú"
            help: "Las quitaste con clic derecho → «Quitar del menú». Siguen instaladas."
            icon: "visibility_off"
            PillButton { text: "Volver a mostrarlas"; icon: "visibility"; onClicked: Apps.unhideAll() }
        }
    }
}
