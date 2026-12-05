import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// Modos (como en el celular): una tarjeta por modo con lo que cambia y su botón; los propios se editan aquí.
// Idea tomada de Quantum Linux 2.0 (GPL-3.0-or-later, ver CREDITOS.md).
ColumnLayout {
    id: page
    spacing: 24
    property string editing: ""            // id del modo propio que se está editando

    Group {
        title: "Tus modos"
        help: "Al activar uno, cambia varias cosas a la vez. Al desactivarlo, todo vuelve a como estaba. También desde el centro de control."
        Repeater {
            model: Modes.all
            Item {
                id: row
                required property var modelData
                readonly property bool on: Modes.activeId === modelData.id
                Layout.fillWidth: true
                implicitHeight: 64
                Rectangle { visible: row.y > 2; y: -4; width: parent.width; height: 1; color: Theme.alpha(Theme.fg, 0.07) }
                RowLayout {
                    anchors.fill: parent
                    spacing: 12
                    Rectangle {
                        implicitWidth: 40; implicitHeight: 40; radius: 12
                        color: row.on ? Theme.primary : Theme.alpha(Theme.primary, 0.12)
                        Icon { anchors.centerIn: parent; text: row.modelData.icon; size: 22; fill: row.on ? 1 : 0; color: row.on ? Theme.primaryFg : Theme.primary }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Txt {
                            Layout.fillWidth: true
                            text: row.modelData.name
                            font.weight: Font.DemiBold; font.pixelSize: Theme.textNormal + 1
                            elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
                        }
                        Txt {
                            Layout.fillWidth: true
                            text: Modes.summary(row.modelData)
                            color: Theme.fgMuted; font.pixelSize: Theme.textSmall + 1
                            elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
                        }
                    }
                    PillButton {
                        visible: !row.modelData.builtin
                        icon: "edit"; text: "Editar"
                        onClicked: page.editing = page.editing === row.modelData.id ? "" : row.modelData.id
                    }
                    PillButton {
                        text: row.on ? "Desactivar" : "Activar"
                        icon: row.on ? "toggle_on" : "play_arrow"
                        strong: !row.on
                        onClicked: Modes.toggle(row.modelData.id)
                    }
                }
            }
        }
        PillButton {
            Layout.topMargin: 4
            icon: "add"; text: "Crear un modo"
            onClicked: { const m = Modes.newMode(); Modes.save(m); page.editing = m.id; }
        }
    }

    // editor de un modo propio
    Group {
        id: editor
        readonly property var m: Modes.custom.find(x => x.id === page.editing) ?? null
        visible: !!m
        title: "Editar modo"
        function put(k, v) { const n = Object.assign({}, m); n[k] = v; Modes.save(n); }

        OptionRow {
            title: "Nombre"; icon: "badge"
            Rectangle {
                implicitWidth: 240; implicitHeight: 40; radius: 20
                color: Theme.surfaceHigh
                TextInput {
                    anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    text: editor.m ? editor.m.name : ""
                    color: Theme.fg; font.family: Theme.font; font.pixelSize: Theme.textNormal
                    selectionColor: Theme.alpha(Theme.primary, 0.4)
                    maximumLength: 32
                    onEditingFinished: if (editor.m && text.trim()) editor.put("name", text.trim())
                }
            }
        }
        OptionRow {
            title: "Ícono"; icon: editor.m ? editor.m.icon : "tune"
            Segmented {
                options: [{ v: "tune", i: "tune", t: "" }, { v: "spa", i: "spa", t: "" }, { v: "menu_book", i: "menu_book", t: "" },
                          { v: "music_note", i: "music_note", t: "" }, { v: "work", i: "work", t: "" }, { v: "movie", i: "movie", t: "" }]
                value: editor.m ? editor.m.icon : "tune"
                onPicked: v => editor.put("icon", v)
            }
        }
        // cada cosa: no cambiarla, encenderla o apagarla
        Repeater {
            model: [{ k: "dnd", t: "No molestar", i: "do_not_disturb_on" }, { k: "nightLight", t: "Luz nocturna", i: "nightlight" },
                    { k: "sounds", t: "Sonidos del sistema", i: "volume_up" }, { k: "autohide", t: "Barra de tareas que se esconde", i: "visibility_off" }]
            OptionRow {
                id: fr
                required property var modelData
                title: modelData.t; icon: modelData.i
                Segmented {
                    options: [{ v: "keep", t: "No cambiar" }, { v: "on", t: "Activar" }, { v: "off", t: "Desactivar" }]
                    value: !editor.m || editor.m[fr.modelData.k] === null || editor.m[fr.modelData.k] === undefined ? "keep"
                         : editor.m[fr.modelData.k] ? "on" : "off"
                    onPicked: v => editor.put(fr.modelData.k, v === "keep" ? null : v === "on")
                }
            }
        }
        OptionRow {
            title: "Modo"; icon: "dark_mode"
            Segmented {
                options: [{ v: "keep", t: "No cambiar" }, { v: "dark", t: "Oscuro" }, { v: "light", t: "Claro" }]
                value: !editor.m || editor.m.dark === null || editor.m.dark === undefined ? "keep" : editor.m.dark ? "dark" : "light"
                onPicked: v => editor.put("dark", v === "keep" ? null : v === "dark")
            }
        }
        OptionRow {
            title: "Animaciones"; icon: "animation"
            Segmented {
                options: [{ v: "keep", t: "No cambiar" }, { v: "smooth", t: "Suaves" }, { v: "fast", t: "Rápidas" }, { v: "none", t: "Ninguna" }]
                value: editor.m && editor.m.animations ? editor.m.animations : "keep"
                onPicked: v => editor.put("animations", v === "keep" ? null : v)
            }
        }
        RowLayout {
            Layout.topMargin: 4
            spacing: 12
            PillButton { icon: "check"; text: "Listo"; strong: true; onClicked: page.editing = "" }
            PillButton { icon: "delete"; text: "Eliminar este modo"; danger: true; onClicked: { Modes.remove(page.editing); page.editing = ""; } }
        }
    }

    Txt {
        Layout.fillWidth: true
        text: "Modo = lo que haces ahora. Perfil = para qué usas tu PC. Estilo = cómo se ve."
        color: Theme.fgMuted; font.pixelSize: Theme.textSmall
        wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
    }
}
