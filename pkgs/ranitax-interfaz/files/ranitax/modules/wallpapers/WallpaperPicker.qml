import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services
import qs.components

// Selector de fondos (Super + W): una tira flotante sobre la barra de tareas con
// los fondos del sistema y de tu carpeta Imágenes/Fondos, más claro/oscuro y
// colores del fondo. Elegir uno cambia todo el sistema al instante.
PanelWindow {
    id: win

    readonly property bool open: Shell.wallpapersOpen
    property real progress: 0
    property var walls: []
    property int omittedCount: 0

    visible: open || progress > 0.001
    screen: Wm.screen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "ranitax-wallpapers"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Normal
    color: "transparent"

    function runOpenAnim(v: bool): void {
        anim.to = v ? 1 : 0;
        anim.duration = v ? 420 : 190;
        anim.easing.type = v ? Easing.OutBack : Easing.InCubic;
        anim.restart();
        if (v) reloadWalls();
    }
    Component.onCompleted: if (open) runOpenAnim(true)
    onOpenChanged: runOpenAnim(open)
    NumberAnimation { id: anim; target: win; property: "progress"; easing.overshoot: 1.15 }

    readonly property string current: Settings.appearance.wallpaper
    readonly property string sysDir: "/usr/share/backgrounds/ranitax"
    readonly property var custom: Settings.appearance.customWallpapers ?? []
    readonly property var dirs: Settings.appearance.wallpaperDirs ?? []
    readonly property bool workshopOn: Settings.appearance.workshopEnabled ?? true
    onCustomChanged: if (open) reloadWalls()
    onDirsChanged: if (open) reloadWalls()
    onWorkshopOnChanged: if (open) reloadWalls()

    function reloadWalls(): void {
        lister.command = Settings.wallIndexCommand();
        lister.running = true;
    }

    // Índice unificado (ranitax-fondos-indice: sistema + carpetas + Steam Workshop video)
    Process {
        id: lister
        property string buf: ""
        stdout: StdioCollector { onStreamFinished: lister.buf = text }
        onExited: (code) => {
            if (code === 0) {
                const parsed = Settings.parseWallIndex(buf);
                win.walls = parsed.items;
                win.omittedCount = parsed.omitted;
            } else {
                fallbackLister.running = true;
            }
        }
    }
    // Respaldo si ranitax-fondos-indice aún no está instalado en el sistema
    Process {
        id: fallbackLister
        command: ["bash", "-c", Settings.wallListScript, "bash"].concat(win.custom).concat(win.dirs).concat([
            win.sysDir, Quickshell.env("RANITAX_WALLPAPERS") || "/usr/share/backgrounds/ranitax",
            (Quickshell.env("RANITAX_WALLPAPERS") || "/usr/share/backgrounds/ranitax") + "/animados",
            Quickshell.env("HOME") + "/Imágenes/Fondos", Quickshell.env("HOME") + "/Pictures/Wallpapers"
        ])
        stdout: StdioCollector {
            onStreamFinished: {
                win.walls = text.trim().split("\n").filter(s => s.length).map(p => ({
                    origin: win.custom.indexOf(p) >= 0 ? "propio" : "sistema",
                    path: p, preview: "", title: p.substring(p.lastIndexOf("/") + 1),
                    kind: Settings.isAnimated(p) ? "video" : "imagen"
                }));
                win.omittedCount = 0;
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: win.open
        onClicked: Shell.wallpapersOpen = false
    }

    Card {
        id: card
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 80
        width: Math.min(parent.width - 40, Math.max(640, row.implicitWidth + 48))
        height: 228
        color: Theme.alpha(Theme.surface, 0.94)
        opacity: Math.min(1, win.progress * 1.4)
        scale: 0.94 + 0.06 * win.progress
        transformOrigin: Item.Bottom
        transform: Translate { y: (1 - win.progress) * 40 }
        focus: win.open
        Keys.onEscapePressed: Shell.wallpapersOpen = false

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 14

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Icon { text: "wallpaper"; size: 22; fill: 1; color: Theme.primary }
                Txt { text: "Fondo de pantalla"; font.weight: Font.Bold; font.pixelSize: Theme.textLarge }
                Txt {
                    visible: win.omittedCount > 0
                    text: "· " + win.omittedCount + " escena/web omitidos"
                    color: Theme.fgMuted
                    font.pixelSize: Theme.textSmall
                }
                Item { Layout.fillWidth: true }
                // claro / oscuro
                Rectangle {
                    implicitWidth: modeRow.implicitWidth + 24; implicitHeight: 36; radius: 18
                    color: Theme.surfaceHigh
                    RowLayout {
                        id: modeRow
                        anchors.centerIn: parent
                        spacing: 4
                        Repeater {
                            model: [{ m: "dark", i: "dark_mode", t: "Oscuro" }, { m: "light", i: "light_mode", t: "Claro" }]
                            Rectangle {
                                required property var modelData
                                readonly property bool on: Settings.appearance.mode === modelData.m
                                implicitWidth: mr.implicitWidth + 20; implicitHeight: 28; radius: 14
                                color: on ? Theme.primaryContainer : "transparent"
                                Behavior on color { ColorAnimation { duration: Theme.animFast } }
                                RowLayout {
                                    id: mr
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Icon { text: modelData.i; size: 16; fill: parent.parent.on ? 1 : 0; color: parent.parent.on ? Theme.primaryContainerFg : Theme.fg }
                                    Txt { text: modelData.t; font.pixelSize: Theme.textSmall; font.weight: Font.DemiBold; color: parent.parent.on ? Theme.primaryContainerFg : Theme.fg }
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Settings.set("appearance", "mode", modelData.m) }
                            }
                        }
                    }
                }
                // colores del fondo
                Rectangle {
                    readonly property bool on: Settings.appearance.dynamicColors
                    implicitWidth: dynRow.implicitWidth + 24; implicitHeight: 36; radius: 18
                    color: on ? Theme.alpha(Theme.primary, 0.18) : Theme.surfaceHigh
                    border.width: on ? 1 : 0
                    border.color: Theme.alpha(Theme.primary, 0.5)
                    RowLayout {
                        id: dynRow
                        anchors.centerIn: parent
                        spacing: 6
                        Icon { text: "palette"; size: 16; fill: parent.parent.on ? 1 : 0; color: parent.parent.on ? Theme.primary : Theme.fg }
                        Txt { text: "Colores del fondo"; font.pixelSize: Theme.textSmall; font.weight: Font.DemiBold }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Settings.set("appearance", "dynamicColors", !parent.on) }
                }
            }

            // miniaturas
            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: row.implicitWidth
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Row {
                    id: row
                    spacing: 14
                    // Fondo vivo: la charca de noche animada (LiveWallpaper)
                    Rectangle {
                        id: liveTile
                        readonly property bool on: Settings.appearance.wallpaper === "ranitax:live"
                        width: 240; height: 140; radius: 18
                        color: "#1a1b26"
                        border.width: on ? 3 : 0
                        border.color: Theme.primary
                        clip: true
                        opacity: Math.min(1, Math.max(0, win.progress * 3))
                        scale: (liveArea.containsMouse ? 1.05 : 1) * (0.9 + 0.1 * Math.min(1, win.progress))
                        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        LiveWallpaper { anchors.fill: parent; anchors.margins: liveTile.on ? 3 : 0; running: win.open }
                        Rectangle {
                            anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 8
                            width: liveT.implicitWidth + 16; height: 24; radius: 12
                            color: Qt.rgba(0, 0, 0, 0.55)
                            Txt { id: liveT; anchors.centerIn: parent; text: "Charca viva"; font.pixelSize: Theme.textSmall; font.weight: Font.Bold; color: "white" }
                        }
                        MouseArea {
                            id: liveArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Settings.set("appearance", "wallpaper", "ranitax:live")
                        }
                    }
                    Repeater {
                        model: win.walls
                        Rectangle {
                            id: tile
                            required property var modelData
                            required property int index
                            readonly property string wallPath: modelData.path
                            readonly property bool on: wallPath === win.current
                            readonly property string previewUrl: Settings.wallPreviewUrl(modelData)
                            readonly property bool gifPreview: Settings.isGifPath(modelData.preview || "")
                            width: 240; height: 140; radius: 18
                            color: Theme.surfaceHigh
                            border.width: on ? 3 : 0
                            border.color: Theme.primary
                            clip: true
                            // entrada escalonada
                            opacity: Math.min(1, Math.max(0, win.progress * 3 - index * 0.25))
                            scale: (tileArea.containsMouse ? 1.05 : 1) * (0.9 + 0.1 * Math.min(1, win.progress))
                            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            Image {
                                id: th
                                anchors.fill: parent
                                anchors.margins: tile.on ? 3 : 0
                                source: tile.previewUrl
                                sourceSize: Qt.size(480, 270)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: false
                                onStatusChanged: if (status === Image.Error) source = Settings.wallThumbFallback(tile.wallPath)
                            }
                            // GIF de Workshop solo se anima en hover para no disparar la CPU
                            Loader {
                                anchors.fill: parent
                                anchors.margins: tile.on ? 3 : 0
                                active: tile.gifPreview && tileArea.containsMouse && win.open
                                sourceComponent: AnimatedImage {
                                    source: tile.previewUrl
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: false
                                    playing: true
                                }
                            }
                            Rectangle {
                                visible: tile.modelData.kind === "video" || Settings.isAnimated(tile.wallPath)
                                anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 10
                                width: badgeRow.implicitWidth + 14; height: 26; radius: 13; color: Qt.rgba(0, 0, 0, 0.58)
                                Row {
                                    id: badgeRow; anchors.centerIn: parent; spacing: 4
                                    Icon { anchors.verticalCenter: parent.verticalCenter; text: "play_circle"; size: 16; fill: 1; color: "white" }
                                    Txt {
                                        visible: tile.modelData.origin === "workshop"
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: tile.modelData.title || "Workshop"
                                        font.pixelSize: Theme.textSmall - 1; font.weight: Font.Bold; color: "white"
                                        elide: Text.ElideRight; width: Math.min(implicitWidth, 140)
                                    }
                                }
                            }
                            Rectangle {
                                visible: tile.on
                                anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 10
                                width: 30; height: 30; radius: 15; color: Theme.primary
                                Icon { anchors.centerIn: parent; text: "check"; size: 20; color: Theme.primaryFg }
                            }
                            MouseArea {
                                id: tileArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Settings.set("appearance", "wallpaper", tile.wallPath)
                            }
                            // los fondos propios se pueden quitar de la lista (el archivo no se borra)
                            Rectangle {
                                readonly property bool mine: win.custom.indexOf(tile.wallPath) >= 0
                                visible: mine && !tile.on && (tileArea.containsMouse || rmArea.containsMouse)
                                anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 10
                                width: 30; height: 30; radius: 15
                                color: rmArea.containsMouse ? Theme.error : Qt.rgba(0, 0, 0, 0.6)
                                Icon { anchors.centerIn: parent; text: "close"; size: 18; color: "white" }
                                MouseArea {
                                    id: rmArea
                                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: Settings.forgetWallpaper(tile.wallPath)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
