import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// Ventanas y animaciones: esquinas, velocidad, botones de ventana y efectos.
ColumnLayout {
    id: page

    spacing: 16

    // Ventanita de muestra con su barra de título.
    component WinArt: Item {
        id: wa
        property real corner: 12
        property bool btnLeft: false
        property string style: Settings.windows.buttonStyle
        readonly property bool mac: style === "mac"
        Rectangle {
            anchors.fill: parent
            anchors.margins: 6
            radius: wa.corner
            color: Theme.surface
            border.width: 1
            border.color: Theme.alpha(Theme.fg, 0.12)
            clip: true
            layer.enabled: Theme.clipLayers; layer.effect: RoundClip { radius: wa.corner }
            Rectangle {
                width: parent.width; height: 24
                color: Theme.surfaceHighest
                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    x: wa.btnLeft ? 64 : 10
                    text: "Mi ventana"
                    font.pixelSize: Theme.textSmall
                    color: Theme.fgMuted
                }
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    x: wa.btnLeft ? 9 : parent.width - width - 10
                    spacing: wa.mac ? 6 : 8
                    Repeater {
                        // [color de macOS, símbolo]; a la izquierda cerrar-minimizar-maximizar, a la derecha al revés
                        model: wa.btnLeft ? [[Theme.winClose, "close"], [Theme.winMin, "remove"], [Theme.winMax, "crop_square"]]
                                          : [[Theme.winMin, "remove"], [Theme.winMax, "crop_square"], [Theme.winClose, "close"]]
                        Item {
                            id: b
                            required property var modelData
                            width: wa.mac ? 11 : 14; height: width
                            Rectangle {
                                anchors.fill: parent; radius: width / 2
                                visible: wa.style !== "minimal"
                                color: wa.mac ? b.modelData[0] : Theme.surfaceContainer
                            }
                            Icon { anchors.centerIn: parent; visible: !wa.mac; text: b.modelData[1]; size: 11; color: Theme.fg }
                        }
                    }
                }
            }
            Column {
                x: 12; y: 36; spacing: 7
                Rectangle { width: 70; height: 7; radius: 3.5; color: Theme.primary }
                Rectangle { width: 110; height: 7; radius: 3.5; color: Theme.alpha(Theme.fg, 0.2) }
                Rectangle { width: 90; height: 7; radius: 3.5; color: Theme.alpha(Theme.fg, 0.2) }
            }
        }
    }

    Group {
        title: "Estilos rápidos de decoración"
        help: "Aplica esquinas, bordes, sombras, separación y barra de título con un clic."
        icon: "palette"
        GridLayout {
            Layout.fillWidth: true
            columns: page.width > 760 ? 4 : 2
            columnSpacing: 12; rowSpacing: 12
            Repeater {
                model: [
                    { t: "Ranitax suave", h: "Redondeado, sombra suave y acento.", c: 20, b: "mac",
                      v: { windows: { corners: "round", shadows: "soft", border: "accent", borderSize: 2, gaps: 10, dimInactive: 0, titlebars: true, buttonStyle: "mac", animations: "smooth" } } },
                    { t: "Vidrio compacto", h: "Borde de vidrio y separación ajustada.", c: 10, b: "modern",
                      v: { windows: { corners: "soft", shadows: "soft", border: "glass", borderSize: 1, gaps: 6, dimInactive: 0.12, titlebars: true, buttonStyle: "modern", animations: "normal" } } },
                    { t: "Enfoque Gamer", h: "Sin distracciones, sin sombras y rápido.", c: 3, b: "minimal",
                      v: { windows: { corners: "sharp", shadows: "none", border: "accent", borderSize: 2, gaps: 4, dimInactive: 0.2, titlebars: false, buttonStyle: "minimal", animations: "fast" } } },
                    { t: "Minimal limpio", h: "Aireado, plano y sin recargar.", c: 18, b: "minimal",
                      v: { windows: { corners: "round", shadows: "none", border: "glass", borderSize: 1, gaps: 14, dimInactive: 0, titlebars: true, buttonStyle: "minimal", animations: "normal" } } }
                ]
                ChoiceCard {
                    id: decPreset
                    required property var modelData
                    title: modelData.t
                    help: modelData.h
                    previewHeight: 84
                    Layout.fillHeight: true
                    selected: Settings.windows.corners === modelData.v.windows.corners
                              && Settings.windows.shadows === modelData.v.windows.shadows
                              && Settings.windows.border === modelData.v.windows.border
                              && Settings.windows.gaps === modelData.v.windows.gaps
                    onClicked: Settings.setMany(decPreset.modelData.v)
                    WinArt { anchors.fill: parent; corner: decPreset.modelData.c; style: decPreset.modelData.b }
                }
            }
        }
    }

    Group {
        title: "Esquinas"
        help: "Qué tan redondeados se ven los paneles, menús y tarjetas."
        icon: "rounded_corner"
        RowLayout {
            Layout.fillWidth: true
            spacing: 14
            Repeater {
                model: [{ v: "sharp", t: "Rectas", c: 3 }, { v: "soft", t: "Suaves", c: 10 }, { v: "round", t: "Redondeadas", c: 20 }]
                ChoiceCard {
                    id: cc
                    required property var modelData
                    title: modelData.t
                    selected: Settings.windows.corners === modelData.v
                    previewHeight: 96
                    onClicked: Settings.set("windows", "corners", modelData.v)
                    WinArt { anchors.fill: parent; corner: cc.modelData.c }
                }
            }
        }
    }

    Group {
        title: "Botones de las ventanas"
        help: "La barra de arriba de cada ventana, con minimizar, maximizar y cerrar. Las apps que ya traen su propia barra (como la Ribbit Store) la conservan."
        icon: "web_asset"
        RowLayout {
            Layout.fillWidth: true
            spacing: 14
            ChoiceCard {
                title: "A la derecha"
                help: "Como en Windows."
                selected: !Settings.windows.buttonsLeft
                previewHeight: 96
                onClicked: Settings.set("windows", "buttonsLeft", false)
                WinArt { anchors.fill: parent; corner: 10 }
            }
            ChoiceCard {
                title: "A la izquierda"
                help: "Como en macOS."
                selected: Settings.windows.buttonsLeft
                previewHeight: 96
                onClicked: Settings.set("windows", "buttonsLeft", true)
                WinArt { anchors.fill: parent; corner: 10; btnLeft: true }
            }
        }
        OptionRow {
            title: "Barra de título"
            help: "Muestra la barra con el nombre y los botones en las ventanas."
            Toggle { checked: Settings.windows.titlebars; onToggled: c => Settings.set("windows", "titlebars", c) }
        }
        OptionRow {
            title: "Estilo de los botones"
            enabled: Settings.windows.titlebars
            Segmented {
                options: [{ v: "mac", t: "Círculos de color" }, { v: "modern", t: "Moderno" }, { v: "minimal", t: "Mínimo" }]
                value: Settings.windows.buttonStyle
                onPicked: v => Settings.set("windows", "buttonStyle", v)
            }
        }
        OptionRow {
            title: "Tamaño de los botones"
            enabled: Settings.windows.titlebars
            Segmented {
                options: [{ v: "small", t: "Pequeños" }, { v: "medium", t: "Medianos" }, { v: "large", t: "Grandes" }]
                value: Settings.windows.buttonSize
                onPicked: v => Settings.set("windows", "buttonSize", v)
            }
        }
        OptionRow {
            title: "Altura de la barra de título"
            enabled: Settings.windows.titlebars
            Slider {
                implicitWidth: 240
                from: 26; to: 44; step: 2
                value: Settings.windows.titleHeight
                text: Math.round(_shown) + " px"
                onMoved: v => Settings.set("windows", "titleHeight", Math.round(v))
            }
        }
    }

    Group {
        title: "Animaciones"
        help: "La velocidad al abrir, cerrar y mover ventanas y paneles."
        icon: "animation"
        OptionRow {
            title: "Velocidad"
            Segmented {
                options: [{ v: "none", t: "Sin animaciones" }, { v: "fast", t: "Rápidas" }, { v: "normal", t: "Normales" }, { v: "smooth", t: "Suaves" }]
                value: Settings.windows.animations
                onPicked: v => Settings.set("windows", "animations", v)
            }
        }
        OptionRow {
            title: "Rebote al abrir"
            help: "Menús, paneles y widgets se abren con un leve rebote, como en iPhone."
            visible: Settings.windows.animations !== "none"
            Toggle { checked: Settings.windows.bounce ?? true; onToggled: c => Settings.set("windows", "bounce", c) }
        }
        OptionRow {
            title: "Al cambiar de escritorio"
            help: "Cómo pasas de un escritorio a otro (Super + número o tres dedos en el touchpad)."
            visible: Settings.windows.animations !== "none"
            Segmented {
                options: [{ v: "slide", t: "Deslizar", i: "swap_horiz" }, { v: "slidevert", t: "Vertical", i: "swap_vert" },
                          { v: "fade", t: "Fundido", i: "gradient" }]
                value: Settings.windows.workspaceAnimation
                onPicked: v => Settings.set("windows", "workspaceAnimation", v)
            }
        }
        OptionRow {
            title: "Al abrir una ventana"
            visible: Settings.ui.advanced && Settings.windows.animations !== "none"
            Segmented {
                options: [{ v: "zoom", t: "Zoom", i: "zoom_in" }, { v: "fade", t: "Aparecer", i: "gradient" },
                          { v: "fire", t: "Fuego", i: "local_fire_department" }, { v: "spin", t: "Girar", i: "autorenew" }]
                value: Settings.windows.openAnimation
                onPicked: v => Settings.set("windows", "openAnimation", v)
            }
        }
    }

    Group {
        title: "Decoración"
        help: "Sombras, bordes y espacio entre ventanas. Se ve al instante."
        icon: "auto_awesome"
        OptionRow {
            title: "Sombra"
            help: "Da profundidad: las ventanas parecen flotar sobre el fondo."
            Segmented {
                options: [{ v: "none", t: "Sin sombra" }, { v: "soft", t: "Suave" }, { v: "strong", t: "Marcada" }]
                value: Settings.windows.shadows
                onPicked: v => Settings.set("windows", "shadows", v)
            }
        }
        OptionRow {
            title: "Borde de la ventana activa"
            help: "El color que marca en qué ventana estás."
            Segmented {
                options: [{ v: "glass", t: "Vidrio", i: "blur_on" }, { v: "accent", t: "Color de acento", i: "palette" },
                          { v: "animated", t: "Animado", i: "motion_photos_on" }]
                value: Settings.windows.border
                onPicked: v => Settings.set("windows", "border", v)
            }
        }
        OptionRow {
            title: "Grosor del borde"
            Slider {
                implicitWidth: 240
                from: 0; to: 4; step: 1
                value: Settings.windows.borderSize
                text: Math.round(_shown) === 0 ? "Sin borde" : Math.round(_shown) + " px"
                onMoved: v => Settings.set("windows", "borderSize", Math.round(v))
            }
        }
        OptionRow {
            title: "Separación entre ventanas"
            help: "El espacio entre ventanas y con los bordes de la pantalla."
            Slider {
                implicitWidth: 240
                from: 0; to: 30; step: 1
                value: Settings.windows.gaps
                text: Math.round(_shown) === 0 ? "Pegadas" : Math.round(_shown) + " px"
                onMoved: v => Settings.set("windows", "gaps", Math.round(v))
            }
        }
        OptionRow {
            title: "Oscurecer las ventanas de fondo"
            help: "Las ventanas que no usas se ven un poco más oscuras, para concentrarte en la activa."
            Slider {
                implicitWidth: 240
                from: 0; to: 0.5; step: 0.05
                value: Settings.windows.dimInactive
                text: _shown < 0.025 ? "No" : Math.round(_shown * 100) + " % más oscuras"
                onMoved: v => Settings.set("windows", "dimInactive", v < 0.025 ? 0 : Math.round(v * 100) / 100)
            }
        }
        OptionRow {
            title: "Opacidad de ventanas"
            help: "Cuando el efecto vidrio en ventanas está activo, controla qué tan opacas se ven."
            Slider {
                implicitWidth: 240
                from: 0.7; to: 1.0; step: 0.02
                value: Settings.appearance.windowOpacity
                text: Math.round(_shown * 100) + " %"
                onMoved: v => Settings.set("appearance", "windowOpacity", Math.round(v * 100) / 100)
            }
        }
    }

    Group {
        title: "Organización"
        icon: "dashboard"
        OptionRow {
            title: "Mosaico automático"
            help: "Las ventanas se acomodan solas una al lado de otra, sin encimarse."
            Toggle { checked: Settings.windows.tiling; onToggled: c => Settings.set("windows", "tiling", c) }
        }
    }

    MoreOptions { hint: "animación al abrir ventanas" }
}
