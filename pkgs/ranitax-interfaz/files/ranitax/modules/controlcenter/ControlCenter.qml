import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Mpris
import Quickshell.Services.UPower
import Quickshell.Io
import qs.services
import qs.components
import "../notifications"

// Centro de control: Wi-Fi y Bluetooth, botones rápidos (editables), energía,
// volumen y brillo, música y notificaciones. Solo íconos de Material Symbols.
PanelWindow {
    id: win

    readonly property bool open: Shell.controlCenterOpen
    property real progress: 0
    visible: open || progress > 0.001
    function runOpenAnim(v: bool): void {
        anim.to = v ? 1 : 0;
        // Tokens de Theme (antes 380/180 fijos que ignoraban la preferencia de animaciones):
        // apertura = animPanel, cierre = anim (más ágil). Ambos escalan con animMult.
        anim.duration = Math.max(1, v ? Theme.animPanel : Theme.anim);
        anim.easing.type = v ? Theme.easeOpen : Easing.InCubic;
        anim.restart();
        if (!v) win.editing = false;
    }
    Component.onCompleted: if (open) runOpenAnim(true)
    onOpenChanged: runOpenAnim(open)
    NumberAnimation { id: anim; target: win; property: "progress"; easing.overshoot: 1.1 }
    screen: Wm.screen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "ranitax-panel"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    // Ocupa toda la pantalla (transparente) para cerrarse al hacer clic fuera del panel
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Normal
    color: "transparent"

    MouseArea {
        anchors.fill: parent
        enabled: win.open
        onClicked: Shell.controlCenterOpen = false
    }

    readonly property var player: Media.player ?? Mpris.players.values[0] ?? null
    readonly property string user: Quickshell.env("USER") ?? ""
    // El centro de control tiene dos páginas: los ajustes rápidos y la lista
    // de redes Wi-Fi (Shell.wifiPage).
    readonly property bool wifiPage: Shell.wifiPage
    readonly property real contentHeight: wifiPage ? wifiPageLayout.implicitHeight : layout.implicitHeight
    property bool editing: false

    // ------------------------------------------------------------ botones rápidos
    // Catálogo: los de interruptor (`on`) y los de acción (abren algo). El orden y cuáles
    // se ven vive en Settings.controlCenter.tiles.
    readonly property var catalog: ({
        dark: { icon: "dark_mode", title: "Modo oscuro" },
        dnd: { icon: "do_not_disturb_on", title: "No molestar" },
        night: { icon: "nightlight", title: "Luz nocturna", more: true },
        game: { icon: "sports_esports", title: "Modo juego" },
        mode: { icon: "self_improvement", title: "Modos", more: true },
        kbd: { icon: "keyboard", title: "Luz del teclado" },
        tiling: { icon: "grid_view", title: "Mosaico" },
        dynamic: { icon: "palette", title: "Tema dinámico" },
        screenshot: { icon: "screenshot_region", title: "Captura", action: true },
        clipboard: { icon: "content_paste", title: "Portapapeles", action: true },
        wallpapers: { icon: "wallpaper", title: "Fondos", action: true },
    })
    // «Luz del teclado» solo existe si el portátil la tiene (KbdLight.available)
    readonly property var allTiles: ["dark", "dnd", "night", "game", "mode", "tiling", "dynamic", "kbd", "screenshot", "clipboard", "wallpapers"]
        .filter(t => t !== "kbd" || KbdLight.available)
    readonly property var tiles: {
        const raw = Array.from(Settings.controlCenter.tiles ?? []);
        const list = raw.filter(t => allTiles.includes(t));
        if (!KbdLight.available && raw.includes("kbd") && list.length === 8 && !list.includes("wallpapers"))
            return list.concat(["wallpapers"]);
        return list;
    }
    readonly property var missing: allTiles.filter(t => !tiles.includes(t))

    function tileOn(id: string): bool {
        switch (id) {
        case "dark": return Settings.appearance.mode === "dark";
        case "dnd": return Settings.notifications.dnd;
        case "night": return Settings.display.nightLight;
        case "game": return Shell.gameMode;
        case "mode": return Modes.activeId !== "";
        case "kbd": return KbdLight.level > 0;
        case "tiling": return Settings.windows.tiling;
        case "dynamic": return Settings.appearance.dynamicColors;
        }
        return false;
    }
    function tileRun(id: string): void {
        switch (id) {
        case "dark": Settings.set("appearance", "mode", Settings.appearance.mode === "dark" ? "light" : "dark"); break;
        case "dnd": Settings.set("notifications", "dnd", !Settings.notifications.dnd); break;
        case "night": Shell.toggleNightLight(); break;
        case "game": Shell.setGameMode(!Shell.gameMode); break;
        case "mode": Modes.quickToggle(); break;
        case "kbd": KbdLight.cycle(); break;
        case "tiling": Settings.set("windows", "tiling", !Settings.windows.tiling); break;
        case "dynamic": Settings.set("appearance", "dynamicColors", !Settings.appearance.dynamicColors); break;
        // la captura de zona espera a que el panel se cierre, para no salir en la foto
        case "screenshot": Shell.closeAll(); shotTimer.restart(); break;
        case "clipboard": Shell.toggleLauncher(true); break;
        case "wallpapers": Shell.toggleWallpapers(); break;
        }
    }
    function tileMore(id: string): void {
        if (id === "night") Shell.personalizePage("display");
        if (id === "mode") Shell.personalizePage("modes");
    }
    function removeTile(id: string): void { Settings.set("controlCenter", "tiles", tiles.filter(t => t !== id)); }
    function addTile(id: string): void { Settings.set("controlCenter", "tiles", tiles.concat([id])); }
    Timer { id: shotTimer; interval: 260; onTriggered: Quickshell.execDetached(["ranitax-screenshot", "zona"]) }

    // Botón de la cuadrícula: ícono arriba y nombre abajo, sin subtítulo.
    component GridTile: Rectangle {
        id: gt
        required property string tileId
        property bool adding: false          // en «Editar»: botón para añadirlo
        readonly property var info: win.catalog[tileId]
        readonly property bool on: !adding && win.tileOn(tileId)
        implicitHeight: 74
        radius: Theme.radius
        color: adding ? "transparent"
             : on ? Theme.primaryContainer
             : ga.containsMouse && !win.editing ? Theme.surfaceHighest : Theme.surfaceHigh
        border.width: adding ? 1 : 0
        border.color: Theme.alpha(Theme.fg, 0.28)
        Behavior on color { ColorAnimation { duration: Theme.anim } }

        ColumnLayout {
            anchors.centerIn: parent
            width: parent.width - 12
            spacing: 4
            Icon {
                Layout.alignment: Qt.AlignHCenter
                // el modo activo muestra su propio ícono y nombre
                text: gt.tileId === "mode" && gt.on && Modes.active ? Modes.active.icon : gt.info.icon
                size: 22
                fill: gt.on ? 1 : 0
                color: gt.on ? Theme.primaryContainerFg : gt.adding ? Theme.alpha(Theme.fg, 0.85) : Theme.fg
            }
            Txt {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: gt.tileId === "mode" && gt.on && Modes.active ? Modes.active.name : gt.info.title
                elide: Text.ElideRight
                font.pixelSize: Theme.textSmall
                font.weight: Font.DemiBold
                color: gt.on ? Theme.primaryContainerFg : gt.adding ? Theme.alpha(Theme.fg, 0.85) : Theme.fg
            }
        }

        MouseArea {
            id: ga
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: e => {
                if (gt.adding) { Sounds.play("click"); win.addTile(gt.tileId); return; }
                if (win.editing) return;
                if (e.button === Qt.RightButton) { if (gt.info.more) { Sounds.play("click"); win.tileMore(gt.tileId); } return; }
                Sounds.play(gt.info.action ? "click" : gt.on ? "toggle-off" : "toggle-on");
                win.tileRun(gt.tileId);
            }
        }

        // acceso a los ajustes del botón (luz nocturna → Pantalla)
        IconButton {
            visible: !!gt.info.more && !win.editing && !gt.adding
            anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 6
            implicitWidth: 22; implicitHeight: 22
            icon: "chevron_right"; iconSize: 16
            iconColor: gt.on ? Theme.primaryContainerFg : Theme.fgMuted
            onClicked: win.tileMore(gt.tileId)
        }
        // en «Editar»: quitar o añadir
        Rectangle {
            visible: win.editing
            anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 4
            width: 22; height: 22; radius: 11
            color: gt.adding ? Theme.primary : Theme.surfaceHighest
            Icon {
                anchors.centerIn: parent
                text: gt.adding ? "add" : "close"
                size: 16
                color: gt.adding ? Theme.primaryFg : Theme.fg
            }
            MouseArea {
                anchors.fill: parent
                anchors.margins: -4
                cursorShape: Qt.PointingHandCursor
                onClicked: { Sounds.play("click"); gt.adding ? win.addTile(gt.tileId) : win.removeTile(gt.tileId); }
            }
        }
    }

    Card {
        id: panel
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: 6
        anchors.rightMargin: 10
        width: 364
        height: Math.min(win.contentHeight + 28, parent.height - 16)
        focus: true

        MouseArea { anchors.fill: parent }  // los clics dentro no cierran el panel
        Keys.onEscapePressed: {
            if (win.editing)
                win.editing = false;
            else if (win.wifiPage)
                Shell.wifiPage = false;
            else
                Shell.controlCenterOpen = false;
        }

        opacity: Math.min(1, win.progress * 1.4)
        scale: 0.95 + 0.05 * win.progress
        transformOrigin: Item.TopRight
        transform: Translate { x: (1 - win.progress) * 40 }

        Flickable {
            id: flick
            anchors.fill: parent
            anchors.margins: 14
            contentHeight: win.contentHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: layout
                width: flick.width
                visible: !win.wifiPage
                // en cristal los módulos flotan como cápsulas sueltas: más aire entre ellos
                spacing: Atomic.on ? 12 : 10

                // Encabezado compacto: usuario y accesos
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Rectangle {
                        implicitWidth: 34
                        implicitHeight: 34
                        radius: 17
                        color: Theme.primary
                        Txt {
                            anchors.centerIn: parent
                            text: win.user.charAt(0).toUpperCase()
                            color: Theme.primaryFg
                            font.weight: Font.Bold
                        }
                    }
                    Txt {
                        Layout.fillWidth: true
                        Layout.leftMargin: 6
                        text: win.user
                        elide: Text.ElideRight
                        font.weight: Font.DemiBold
                    }
                    IconButton {
                        icon: win.editing ? "check" : "edit"
                        iconSize: 18
                        active: win.editing
                        tooltip: win.editing ? "Listo" : "Editar"
                        onClicked: win.editing = !win.editing
                    }
                    IconButton {
                        icon: "settings"; iconSize: 18; tooltip: "Ajustes"
                        onClicked: { Shell.closeAll(); Quickshell.execDetached(["ranitax-centro", "ajustes"]); }
                    }
                    IconButton { icon: "lock"; iconSize: 18; tooltip: "Bloquear"; onClicked: Shell.lock() }
                    IconButton { icon: "power_settings_new"; iconSize: 18; tooltip: "Apagar"; onClicked: Shell.toggleSession() }
                }

                // Fila 1: Wi-Fi y Bluetooth, con su estado
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    ToggleTile {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        icon: Net.icon
                        title: "Wi-Fi"
                        subtitle: Net.label
                        on: Net.wifiEnabled
                        onToggled: Net.toggleWifi()
                        moreVisible: true
                        onMore: Shell.openWifi()
                    }
                    ToggleTile {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        icon: Bt.icon
                        title: "Bluetooth"
                        subtitle: Bt.label
                        on: Bt.enabled
                        onToggled: Bt.toggle()
                        moreVisible: true
                        onMore: { Shell.closeAll(); Quickshell.execDetached(["blueman-manager"]); }
                    }
                }

                // Fila 2: botones rápidos (3 columnas)
                GridLayout {
                    Layout.fillWidth: true
                    columns: 3
                    rowSpacing: 8
                    columnSpacing: 8
                    Repeater {
                        model: win.tiles
                        GridTile {
                            required property string modelData
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            tileId: modelData
                        }
                    }
                }

                // En «Editar»: los que se pueden añadir
                Txt {
                    visible: win.editing && win.missing.length > 0
                    Layout.topMargin: 2
                    text: "Añadir"
                    color: Theme.fgMuted
                    font.pixelSize: Theme.textSmall
                    font.weight: Font.DemiBold
                }
                GridLayout {
                    visible: win.editing && win.missing.length > 0
                    Layout.fillWidth: true
                    columns: 3
                    rowSpacing: 8
                    columnSpacing: 8
                    Repeater {
                        model: win.editing ? win.missing : []
                        GridTile {
                            required property string modelData
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            tileId: modelData
                            adding: true
                        }
                    }
                }

                // Fila 3: energía (selector de 3) y deslizadores
                Rectangle {
                    id: power
                    Layout.fillWidth: true
                    implicitHeight: 40
                    radius: height / 2
                    color: Theme.surfaceHigh
                    border.width: Atomic.on ? 1 : 0
                    border.color: Theme.glassRim
                    readonly property var profiles: [PowerProfile.PowerSaver, PowerProfile.Balanced, PowerProfile.Performance]
                    readonly property int current: profiles.indexOf(PowerProfiles.profile)
                    opacity: current < 0 ? 0.5 : 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 4
                        spacing: 4
                        Repeater {
                            model: [{ icon: "eco", t: "Ahorro" }, { icon: "balance", t: "Equilibrado" }, { icon: "bolt", t: "Rendimiento" }]
                            Rectangle {
                                id: seg
                                required property var modelData
                                required property int index
                                readonly property bool sel: power.current === index
                                readonly property bool usable: power.current >= 0
                                    && (index !== 2 || PowerProfiles.hasPerformanceProfile)
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                Layout.fillHeight: true
                                radius: height / 2
                                color: sel ? Theme.primary : sa.containsMouse && usable ? Theme.surfaceHighest : "transparent"
                                opacity: usable || sel ? 1 : 0.45
                                Behavior on color { ColorAnimation { duration: Theme.anim } }
                                Row {
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Icon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: seg.modelData.icon
                                        size: 16
                                        fill: seg.sel ? 1 : 0
                                        color: seg.sel ? Theme.primaryFg : Theme.fg
                                    }
                                    Txt {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: seg.modelData.t
                                        font.pixelSize: Theme.textSmall
                                        font.weight: seg.sel ? Font.DemiBold : Font.Normal
                                        color: seg.sel ? Theme.primaryFg : Theme.fg
                                    }
                                }
                                MouseArea {
                                    id: sa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: seg.usable && !seg.sel
                                    cursorShape: seg.usable && !seg.sel ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: { Sounds.play("click"); PowerProfiles.profile = power.profiles[seg.index]; }
                                }
                            }
                        }
                    }
                }
                Txt {
                    visible: power.current >= 0 && !PowerProfiles.hasPerformanceProfile
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    Layout.topMargin: -4
                    text: "Este equipo no ofrece perfil de rendimiento."
                    color: Theme.fgMuted
                    font.pixelSize: Theme.textSmall
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                }

                // Controles rápidos de hardware vía ribbit (asíncronos)
                Rectangle {
                    id: hwCard
                    Layout.fillWidth: true
                    property bool expanded: false
                    property bool busy: false
                    property string statusMsg: ""
                    property bool statusErr: false
                    property string gpuMode: ""
                    property string fanMode: ""
                    property int batLimit: 0
                    // qué hay en este equipo: ventilador ASUS (asusctl + DMI de ASUS), gráfica dual (supergfxctl) y batería
                    property bool asus: false
                    property bool dualGpu: false
                    readonly property bool hasBattery: UPower.displayDevice?.isLaptopBattery ?? false
                    visible: dualGpu || asus || hasBattery
                    Process {
                        running: true
                        command: ["sh", "-c", "grep -qi asus /sys/class/dmi/id/sys_vendor 2>/dev/null && command -v asusctl >/dev/null && echo asus; "
                                 + "command -v supergfxctl >/dev/null && echo gfx; true"]
                        stdout: StdioCollector {
                            onStreamFinished: { hwCard.asus = text.includes("asus"); hwCard.dualGpu = text.includes("gfx"); }
                        }
                    }
                    implicitHeight: hwCol.implicitHeight + 16
                    radius: Theme.radius
                    color: Theme.surfaceHigh

                    function runHw(args: var, tag: string, val: var): void {
                        if (busy) return;
                        busy = true;
                        statusMsg = "Aplicando…";
                        statusErr = false;
                        hwProc._tag = tag;
                        hwProc._val = val;
                        hwProc._out = "";
                        hwProc.command = ["ribbit"].concat(args);
                        hwProc.running = true;
                    }

                    Process {
                        id: hwProc
                        property string _tag: ""
                        property var _val: ""
                        property string _out: ""
                        stdout: StdioCollector { onStreamFinished: hwProc._out += text }
                        stderr: StdioCollector { onStreamFinished: hwProc._out += (hwProc._out ? "\n" : "") + text }
                        onExited: (code) => {
                            hwCard.busy = false;
                            hwCard.statusErr = code !== 0;
                            const clean = hwProc._out.replace(/\x1b\[[0-9;]*m/g, "").trim();
                            const firstLine = clean.split(/\r?\n/).find(l => l.trim().length > 0) || "";
                            hwCard.statusMsg = firstLine || (code === 0 ? "Listo." : "No disponible en este equipo.");
                            if (code === 0) {
                                if (hwProc._tag === "gpu") hwCard.gpuMode = String(hwProc._val);
                                else if (hwProc._tag === "fan") hwCard.fanMode = String(hwProc._val);
                                else if (hwProc._tag === "bat") hwCard.batLimit = Number(hwProc._val);
                            }
                        }
                    }

                    ColumnLayout {
                        id: hwCol
                        anchors.left: parent.left; anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 8
                        spacing: 8

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 36
                            radius: Theme.radiusSmall
                            color: hwHdrMa.containsMouse ? Theme.surfaceHighest : "transparent"
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8; anchors.rightMargin: 8
                                spacing: 8
                                Icon { text: "memory"; size: 18; color: Theme.primary }
                                Txt { Layout.fillWidth: true; text: "Hardware (GPU, ventilador y batería)"; font.weight: Font.DemiBold; font.pixelSize: Theme.textSmall + 1 }
                                Icon { text: hwCard.expanded ? "expand_less" : "expand_more"; size: 18; color: Theme.fgMuted }
                            }
                            MouseArea {
                                id: hwHdrMa
                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { Sounds.play("click"); hwCard.expanded = !hwCard.expanded; }
                            }
                        }

                        ColumnLayout {
                            visible: hwCard.expanded
                            Layout.fillWidth: true
                            spacing: 8

                            // Modo GPU (en la sesión en vivo no se puede cambiar: se avisa en vez de mostrar el error)
                            Txt {
                                visible: hwCard.dualGpu && Shell.live
                                Layout.fillWidth: true
                                text: "El cambio de gráfica no está disponible en la sesión en vivo. Instala RanitaxOS para usarlo."
                                color: Theme.fgMuted
                                font.pixelSize: Theme.textSmall
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                            }
                            RowLayout {
                                visible: hwCard.dualGpu && !Shell.live
                                Layout.fillWidth: true
                                spacing: 6
                                Txt { text: "GPU"; color: Theme.fgMuted; font.pixelSize: Theme.textSmall; Layout.preferredWidth: 68 }
                                Repeater {
                                    model: [{ v: "hybrid", t: "Híbrida" }, { v: "integrated", t: "Integrada" }]
                                    Rectangle {
                                        required property var modelData
                                        readonly property bool on: hwCard.gpuMode === modelData.v
                                        Layout.fillWidth: true; implicitHeight: 36; radius: Theme.radiusSmall
                                        color: on ? Theme.primary : (gMa.containsMouse ? Theme.surfaceHighest : Theme.surfaceContainer)
                                        opacity: hwCard.busy ? 0.55 : 1
                                        Txt { anchors.centerIn: parent; width: parent.width - 12; horizontalAlignment: Text.AlignHCenter; text: parent.modelData.t; font.pixelSize: Theme.textSmall; font.weight: parent.on ? Font.Bold : Font.Medium; color: parent.on ? Theme.primaryFg : Theme.fg }
                                        MouseArea { id: gMa; anchors.fill: parent; hoverEnabled: true; enabled: !hwCard.busy; cursorShape: Qt.PointingHandCursor; onClicked: { Sounds.play("click"); hwCard.runHw(["gpu", parent.modelData.v], "gpu", parent.modelData.v); } }
                                    }
                                }
                            }

                            // Ventilador (solo portátiles ASUS con asusctl)
                            RowLayout {
                                visible: hwCard.asus
                                Layout.fillWidth: true
                                spacing: 6
                                Txt { text: "Ventilador"; color: Theme.fgMuted; font.pixelSize: Theme.textSmall; Layout.preferredWidth: 68 }
                                Repeater {
                                    model: [{ v: "quiet", t: "Silencio" }, { v: "balanced", t: "Equilib." }, { v: "turbo", t: "Turbo" }]
                                    Rectangle {
                                        required property var modelData
                                        readonly property bool on: hwCard.fanMode === modelData.v
                                        Layout.fillWidth: true; implicitHeight: 36; radius: Theme.radiusSmall
                                        color: on ? Theme.primary : (fMa.containsMouse ? Theme.surfaceHighest : Theme.surfaceContainer)
                                        opacity: hwCard.busy ? 0.55 : 1
                                        Txt { anchors.centerIn: parent; width: parent.width - 8; horizontalAlignment: Text.AlignHCenter; text: parent.modelData.t; font.pixelSize: Theme.textSmall; font.weight: parent.on ? Font.Bold : Font.Medium; color: parent.on ? Theme.primaryFg : Theme.fg }
                                        MouseArea { id: fMa; anchors.fill: parent; hoverEnabled: true; enabled: !hwCard.busy; cursorShape: Qt.PointingHandCursor; onClicked: { Sounds.play("click"); hwCard.runHw(["fan", parent.modelData.v], "fan", parent.modelData.v); } }
                                    }
                                }
                            }

                            // Límite de batería (solo en portátiles con batería)
                            RowLayout {
                                visible: hwCard.hasBattery
                                Layout.fillWidth: true
                                spacing: 6
                                Txt { text: "Batería"; color: Theme.fgMuted; font.pixelSize: Theme.textSmall; Layout.preferredWidth: 68 }
                                Repeater {
                                    model: [60, 80, 100]
                                    Rectangle {
                                        required property int modelData
                                        readonly property bool on: hwCard.batLimit === modelData
                                        Layout.fillWidth: true; implicitHeight: 36; radius: Theme.radiusSmall
                                        color: on ? Theme.primary : (bMa.containsMouse ? Theme.surfaceHighest : Theme.surfaceContainer)
                                        opacity: hwCard.busy ? 0.55 : 1
                                        Txt { anchors.centerIn: parent; width: parent.width - 8; horizontalAlignment: Text.AlignHCenter; text: parent.modelData + " %"; font.pixelSize: Theme.textSmall; font.weight: parent.on ? Font.Bold : Font.Medium; color: parent.on ? Theme.primaryFg : Theme.fg }
                                        MouseArea { id: bMa; anchors.fill: parent; hoverEnabled: true; enabled: !hwCard.busy; cursorShape: Qt.PointingHandCursor; onClicked: { Sounds.play("click"); hwCard.runHw(["battery", String(parent.modelData)], "bat", parent.modelData); } }
                                    }
                                }
                            }

                            Txt {
                                visible: hwCard.statusMsg !== ""
                                Layout.fillWidth: true
                                text: hwCard.statusMsg
                                color: hwCard.statusErr ? Theme.error : Theme.primary
                                font.pixelSize: Theme.textSmall
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                            }
                        }
                    }
                }
                QSlider {
                    Layout.fillWidth: true
                    icon: Audio.icon
                    value: Audio.muted ? 0 : Audio.volume
                    onMoved: v => Audio.setVolume(v)
                    onIconClicked: Audio.toggleMute()
                }
                RowLayout {
                    visible: !Audio.ready
                    Layout.fillWidth: true
                    spacing: 8
                    Icon { text: "volume_off"; size: 18; color: Theme.error }
                    Txt { Layout.fillWidth: true; text: "Sin salida de audio"; font.pixelSize: Theme.textSmall; color: Theme.fgMuted }
                    PillButton {
                        icon: "refresh"
                        text: "Reiniciar"
                        onClicked: Quickshell.execDetached(["systemctl", "--user", "restart", "pipewire", "pipewire-pulse", "wireplumber"])
                    }
                }
                QSlider {
                    Layout.fillWidth: true
                    visible: Brightness.available
                    icon: "brightness_6"
                    value: Brightness.value
                    onMoved: v => Brightness.set(v)
                }

                // Música
                Rectangle {
                    id: musicCard
                    readonly property string mediaArt: win.player === Media.player && Media.artUrl ? Media.artUrl : (win.player?.trackArtUrl ?? "")
                    readonly property string mediaTitle: (win.player === Media.player && Media.title ? Media.title : win.player?.trackTitle) || "Sin título"
                    readonly property string mediaArtist: (win.player === Media.player && Media.artist ? Media.artist : win.player?.trackArtist) || win.player?.identity || ""
                    Layout.fillWidth: true
                    visible: win.player !== null
                    implicitHeight: 64
                    radius: Theme.radius
                    color: Theme.surfaceHigh
                    clip: true
                    border.width: Atomic.on ? 1 : 0
                    border.color: Theme.glassRim

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 10

                        Rectangle {
                            implicitWidth: 48
                            implicitHeight: 48
                            radius: 10
                            color: Theme.surfaceHighest
                            clip: true
                            Image {
                                anchors.fill: parent
                                source: musicCard.mediaArt
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }
                            Icon {
                                anchors.centerIn: parent
                                visible: !musicCard.mediaArt
                                text: "music_note"
                                color: Theme.fgMuted
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Txt { Layout.fillWidth: true; text: musicCard.mediaTitle; elide: Text.ElideRight; font.weight: Font.DemiBold }
                            Txt { Layout.fillWidth: true; text: musicCard.mediaArtist; elide: Text.ElideRight; color: Theme.fgMuted; font.pixelSize: Theme.textSmall }
                        }
                        IconButton { icon: "skip_previous"; iconSize: 18; onClicked: win.player.previous() }
                        IconButton {
                            icon: win.player?.isPlaying ? "pause" : "play_arrow"
                            iconSize: 18
                            active: true
                            onClicked: win.player.togglePlaying()
                        }
                        IconButton { icon: "skip_next"; iconSize: 18; onClicked: win.player.next() }
                    }
                }

                // Notificaciones: una línea si no hay ninguna
                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 2
                    spacing: 8
                    Icon {
                        visible: Notifs.count === 0
                        text: "notifications_paused"
                        size: 18
                        color: Theme.fgMuted
                    }
                    Txt {
                        Layout.fillWidth: true
                        text: Notifs.count === 0 ? "Sin notificaciones" : "Notificaciones"
                        color: Notifs.count === 0 ? Theme.fgMuted : Theme.fg
                        font.weight: Notifs.count === 0 ? Font.Normal : Font.Bold
                    }
                    Txt {
                        visible: Notifs.count > 0
                        text: "Borrar todo"
                        color: Theme.primary
                        font.weight: Font.DemiBold
                        font.pixelSize: Theme.textSmall
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Notifs.clearAll()
                        }
                    }
                }

                // Historial (pocas notificaciones: el desplazamiento lo da el panel)
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: Notifs.count > 0
                    spacing: 8
                    Repeater {
                        model: Notifs.list
                        NotifCard {
                            required property var modelData
                            Layout.fillWidth: true
                            notif: modelData
                        }
                    }
                }
            }

            // Página de redes Wi-Fi
            ColumnLayout {
                id: wifiPageLayout
                width: flick.width
                visible: win.wifiPage
                y: win.wifiPage ? 0 : layout.implicitHeight
                spacing: 14

                WifiView {}
            }
        }
    }
}
