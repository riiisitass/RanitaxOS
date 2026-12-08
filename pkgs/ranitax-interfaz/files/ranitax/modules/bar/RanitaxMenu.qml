import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components

// Menú superior izquierdo propio de RanitaxOS: accesos rápidos, Modo Juego,
// decoración, mantenimiento y sesión. Cargado bajo LazyLoader (0 RAM cerrado).
PanelWindow {
    id: win

    readonly property bool open: Shell.ranitaxMenuOpen
    property real progress: 0

    visible: open || progress > 0.001
    screen: Wm.screen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "ranitax-menu"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"

    readonly property string user: Quickshell.env("USER") ?? ""
    readonly property bool floatingBar: Atomic.on || Settings.layout.topBar.floating

    function runOpenAnim(v: bool): void {
        anim.to = v ? 1 : 0;
        anim.duration = v ? 220 : 140;
        anim.duration = v ? Theme.animSlow : 140;
        anim.easing.type = v ? Theme.easeOpen : Easing.InCubic;
        anim.restart();
    }
    Component.onCompleted: if (open) { runOpenAnim(true); card.forceActiveFocus(); }
    onOpenChanged: { runOpenAnim(open); if (open) card.forceActiveFocus(); }
    NumberAnimation { id: anim; target: win; property: "progress" }

    function runAndClose(fn): void {
        Shell.ranitaxMenuOpen = false;
        fn();
    }

    MouseArea {
        anchors.fill: parent
        enabled: win.open
        onClicked: Shell.ranitaxMenuOpen = false
    }

    Card {
        id: card
        x: 10
        y: win.floatingBar ? 58 : 50
        width: Math.min(336, parent.width - 20)
        implicitHeight: col.implicitHeight + 28
        radius: Theme.radiusLarge
        color: Theme.alpha(Theme.surface, Math.max(0.95, Theme.glassOpacity("panels")))
        border.width: 1
        border.color: Theme.alpha(Theme.fg, 0.1)
        opacity: win.progress
        scale: 0.96 + 0.04 * win.progress
        transformOrigin: Item.TopLeft
        transform: Translate { y: (1 - win.progress) * -10 }
        focus: true
        Keys.onEscapePressed: Shell.ranitaxMenuOpen = false

        AccentLine {}
        MouseArea { anchors.fill: parent }

        component MenuRow: Rectangle {
            id: mr
            property string icon: ""
            property string label: ""
            property string hint: ""
            property bool active: false
            signal triggered()
            Layout.fillWidth: true
            implicitHeight: 38
            radius: Theme.radiusSmall
            color: active ? Theme.alpha(Theme.primary, 0.16)
                 : mrArea.containsMouse ? Theme.surfaceHigh : "transparent"
            border.width: active ? 1 : 0
            border.color: Theme.alpha(Theme.primary, 0.45)
            Behavior on color { ColorAnimation { duration: Theme.animFast } }
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10; anchors.rightMargin: 10
                spacing: 10
                Icon {
                    text: mr.icon
                    size: 18; fill: mr.active ? 1 : 0
                    color: mr.active ? Theme.primary : Theme.fgMuted
                }
                Txt {
                    Layout.fillWidth: true
                    text: mr.label
                    font.weight: mr.active ? Font.Bold : Font.Medium
                    elide: Text.ElideRight
                }
                Txt {
                    visible: mr.hint !== ""
                    text: mr.hint
                    font.pixelSize: Theme.textSmall - 1
                    font.weight: mr.active ? Font.Bold : Font.Normal
                    color: mr.active ? Theme.primary : Theme.fgMuted
                }
            }
            MouseArea {
                id: mrArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: mr.triggered()
            }
        }

        ColumnLayout {
            id: col
            anchors.left: parent.left; anchors.right: parent.right
            anchors.top: parent.top; anchors.margins: 14
            spacing: 6

            // Cabecera de identidad RanitaxOS
            RowLayout {
                Layout.fillWidth: true
                Layout.bottomMargin: 4
                spacing: 10
                Rectangle {
                    implicitWidth: 40; implicitHeight: 40; radius: 20
                    color: Theme.alpha(Theme.primary, 0.16)
                    border.width: 1; border.color: Theme.alpha(Theme.primary, 0.5)
                    Image {
                        anchors.centerIn: parent
                        width: 28; height: 28
                        source: Theme.mark
                        sourceSize: Qt.size(64, 64)
                        fillMode: Image.PreserveAspectFit
                        cache: false
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Txt { text: "RanitaxOS"; font.weight: Font.Black; font.pixelSize: Theme.textLarge }
                    Txt {
                        text: Shell.gameMode ? "Modo Juego activo" : (win.user ? win.user + " · sesión lista" : "Sesión lista")
                        color: Shell.gameMode ? Theme.primary : Theme.fgMuted
                        font.pixelSize: Theme.textSmall
                        elide: Text.ElideRight
                    }
                }
                Rectangle {
                    implicitWidth: healthBtnRow.implicitWidth + 16; implicitHeight: 30; radius: 15
                    color: healthArea.containsMouse ? Theme.surfaceHighest : Theme.surfaceHigh
                    RowLayout {
                        id: healthBtnRow; anchors.centerIn: parent; spacing: 5
                        Icon { text: "health_and_safety"; size: 15; fill: 1; color: Theme.primary }
                        Txt { text: "Salud"; font.pixelSize: Theme.textSmall; font.weight: Font.DemiBold }
                    }
                    MouseArea {
                        id: healthArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: win.runAndClose(() => Shell.personalizePage("health"))
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.alpha(Theme.fg, 0.08) }

            // Acciones rápidas más usadas
            // con el diseño macOS esta esquina es solo el menú del sistema (las apps: Dock, Super o Ctrl + Esc)
            MenuRow {
                visible: !Shell.macLayout
                icon: "search"; label: "Aplicaciones y comandos"; hint: "Super"
                onTriggered: win.runAndClose(() => Shell.toggleLauncher(false))
            }
            MenuRow {
                icon: "sports_esports"; label: "Modo Juego"
                hint: Shell.gameMode ? "Activo" : "Apagado"
                active: Shell.gameMode
                onTriggered: Shell.setGameMode(!Shell.gameMode)
            }
            MenuRow {
                visible: Settings.gaming.consoleMode
                icon: "stadia_controller"; label: "Modo consola"
                hint: "Botón central del mando"
                onTriggered: win.runAndClose(() => Shell.enterConsole())
            }
            MenuRow {
                visible: Settings.ai.enabled
                icon: "neurology"; label: "Asistente"
                hint: "Super + Shift + A"
                onTriggered: win.runAndClose(() => Shell.toggleAssistant())
            }
            MenuRow {
                icon: "screenshot_region"; label: "Captura de zona"
                onTriggered: win.runAndClose(() => Quickshell.execDetached(["ranitax-screenshot", "zona"]))
            }
            MenuRow {
                icon: "content_paste"; label: "Portapapeles"; hint: "Super + V"
                onTriggered: win.runAndClose(() => Shell.toggleLauncher(true))
            }
            MenuRow {
                icon: "colorize"; label: "Selector de color"
                onTriggered: win.runAndClose(() => Quickshell.execDetached([
                    "sh", "-c",
                    "if command -v hyprpicker >/dev/null; then hyprpicker -a; else notify-send RanitaxOS 'Instala hyprpicker para usar el selector de color'; fi"
                ]))
            }

            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.alpha(Theme.fg, 0.08) }

            // Decoración y sistema
            MenuRow {
                icon: "auto_awesome"; label: "Decoración y ventanas"
                onTriggered: win.runAndClose(() => Shell.personalizePage("windows"))
            }
            MenuRow {
                icon: "wallpaper"; label: "Fondos y Steam Workshop"; hint: "Super + W"
                onTriggered: win.runAndClose(() => Shell.toggleWallpapers())
            }
            MenuRow {
                icon: "monitor"; label: "Monitores y pantalla"
                onTriggered: win.runAndClose(() => Shell.personalizePage("display"))
            }
            MenuRow {
                icon: "system_update"; label: "Actualizar sistema"
                onTriggered: win.runAndClose(() => Quickshell.execDetached(["ranitax-centro", "actualizar"]))
            }
            MenuRow {
                icon: "monitoring"; label: "Monitor de recursos"
                onTriggered: win.runAndClose(() => Quickshell.execDetached(["ranitax-centro", "sistema"]))
            }

            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.alpha(Theme.fg, 0.08) }

            // Pie de sesión compacto
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 2
                spacing: 6
                Repeater {
                    model: [
                        { i: "tune", t: "Ajustes", fn: () => Shell.personalize() },
                        { i: "lock", t: "Bloquear", fn: () => Shell.lock() },
                        { i: "power_settings_new", t: "Sesión", fn: () => Shell.toggleSession() }
                    ]
                    Rectangle {
                        id: footBtn
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: 34; radius: Theme.radiusSmall
                        color: footArea.containsMouse ? Theme.surfaceHighest : Theme.surfaceHigh
                        RowLayout {
                            anchors.centerIn: parent; spacing: 5
                            Icon { text: footBtn.modelData.i; size: 16; color: Theme.fg }
                            Txt { text: footBtn.modelData.t; font.pixelSize: Theme.textSmall; font.weight: Font.DemiBold }
                        }
                        MouseArea {
                            id: footArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: win.runAndClose(footBtn.modelData.fn)
                        }
                    }
                }
            }
        }
    }
}
