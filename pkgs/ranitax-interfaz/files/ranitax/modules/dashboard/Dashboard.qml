import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Mpris
import qs.services
import qs.components
import "../personalize"

// Panel central: baja desde la isla. Pestañas «Inicio» (hora, calendario y música), «Rendimiento»
// (CPU, RAM, disco, temperatura e historial) y «Widgets» (clima opt-in, estado rápido y notas).
// Todas usan las mismas piezas (Tile, TileHeader, QuickRow) para verse parejas.
// Es una tarjeta bajo la barra: no tapa toda la pantalla.
PanelWindow {
    id: win

    readonly property bool open: Shell.dashboardOpen
    property real progress: 0
    property int tab: 0

    visible: open || progress > 0.001
    screen: Wm.screen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "ranitax-dashboard"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Normal
    color: "transparent"

    // abrir con rebote suave; cerrar rápido hacia arriba
    function runOpenAnim(v: bool): void {
        anim.to = v ? 1 : 0;
        anim.duration = v ? 560 : 220;
        anim.easing.type = v ? Easing.OutBack : Easing.InCubic;
        anim.restart();
        if (v) cal.month = new Date();
    }
    Component.onCompleted: if (open) runOpenAnim(true)
    NumberAnimation { id: anim; target: win; property: "progress"; easing.overshoot: 1.25 }

    // las tarjetas entran una tras otra: 0 → 1 para la tarjeta i
    function stage(i: int): real { return Math.max(0, Math.min(1, (progress - 0.12 - i * 0.13) / 0.45)); }

    // abierto con el mouse: se cierra al salir de la tarjeta y de la franja de arriba
    Timer {
        id: leaveTimer
        interval: 450
        onTriggered: if (Shell.dashboardHover && !hover.hovered && !Shell.dashboardZoneHovered) Shell.dashboardOpen = false
    }
    readonly property bool away: Shell.dashboardHover && win.open && !hover.hovered && !Shell.dashboardZoneHovered
    onAwayChanged: away ? leaveTimer.restart() : leaveTimer.stop()

    Binding { target: SysInfo; property: "active"; value: win.open && win.tab === 1 }

    // Clima estrictamente opt-in: solo consulta si el usuario configuró una ciudad.
    readonly property string weatherCity: (Settings.lock.city ?? "").trim()
    function maybeRefreshWeather(): void {
        if (win.open && win.tab === 2 && win.weatherCity !== "") Weather.refresh();
    }
    onOpenChanged: { runOpenAnim(open); maybeRefreshWeather(); }
    onTabChanged: maybeRefreshWeather()

    // Notas rápidas ligeras guardadas en ~/.local/state/ranitax/nota.txt
    property string noteText: ""
    FileView {
        id: noteFile
        path: Theme.stateDir + "/nota.txt"
        printErrors: false
        onLoaded: {
            win.noteText = text();
            if (noteEdit.text !== win.noteText) noteEdit.text = win.noteText;
        }
    }
    Timer {
        id: noteSaveTimer
        interval: 600
        onTriggered: {
            noteSaveProc.command = ["sh", "-c", "mkdir -p \"$1\" && printf '%s' \"$2\" > \"$1/nota.txt\"", "sh", Theme.stateDir, win.noteText];
            noteSaveProc.running = true;
        }
    }
    Process { id: noteSaveProc }

    readonly property var player: Media.player ?? Mpris.players.values[0] ?? null
    readonly property string user: Quickshell.env("USER") ?? ""

    MouseArea {
        anchors.fill: parent
        enabled: win.open
        onClicked: Shell.dashboardOpen = false
    }

    SystemClock { id: clock; precision: SystemClock.Seconds }

    // qs ipc call dashboard open <pestaña>: 0 = Inicio, 1 = Rendimiento, 2 = Widgets
    IpcHandler {
        target: "dashboard"
        function open(tab: int): void {
            if (!Shell.dashboardOpen) Shell.toggleDashboard();
            win.tab = Math.max(0, Math.min(2, tab));
        }
    }

    // ------------------------------------------------------------ piezas comunes
    // Tarjeta de contenido: mismo radio, fondo y borde fino en las tres pestañas
    component Tile: Rectangle {
        radius: Theme.radiusLarge
        color: Theme.surfaceContainer
        border.width: 1
        border.color: Theme.alpha(Theme.fg, 0.06)
    }
    // Encabezado de tarjeta: ícono en un círculo, título y una nota a la derecha
    component TileHeader: RowLayout {
        property string icon: ""
        property string title: ""
        property string note: ""
        property color tone: Theme.primary
        Layout.fillWidth: true
        spacing: 10
        Rectangle {
            implicitWidth: 28; implicitHeight: 28; radius: 14
            color: Theme.alpha(parent.tone, 0.16)
            Icon { anchors.centerIn: parent; text: parent.parent.icon; size: 16; fill: 1; color: parent.parent.tone }
        }
        Txt {
            Layout.fillWidth: true
            text: parent.title
            font.weight: Font.Bold
            elide: Text.ElideRight; maximumLineCount: 1
            verticalAlignment: Text.AlignVCenter
        }
        Txt {
            visible: parent.note !== ""
            Layout.maximumWidth: 160
            text: parent.note
            color: Theme.fgMuted
            font.pixelSize: Theme.textSmall
            elide: Text.ElideRight; maximumLineCount: 1
            verticalAlignment: Text.AlignVCenter
        }
    }
    // Fila de acceso rápido (Widgets): ícono, título, detalle y un control a la derecha
    component QuickRow: Rectangle {
        id: qr
        property string icon: ""
        property string title: ""
        property string sub: ""
        property bool on: false
        property bool clickable: false
        default property alias trailing: trail.data
        signal clicked
        Layout.fillWidth: true
        implicitHeight: 56
        radius: Theme.radius
        color: on ? Theme.primaryContainer : qrArea.containsMouse && clickable ? Theme.surfaceHighest : Theme.surfaceHigh
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
        MouseArea {
            id: qrArea
            anchors.fill: parent
            hoverEnabled: true
            enabled: qr.clickable
            cursorShape: qr.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: qr.clicked()
        }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12; anchors.rightMargin: 8
            spacing: 12
            Rectangle {
                implicitWidth: 32; implicitHeight: 32; radius: 16
                color: qr.on ? Theme.alpha(Theme.primaryContainerFg, 0.14) : Theme.alpha(Theme.primary, 0.14)
                Icon { anchors.centerIn: parent; text: qr.icon; size: 18; fill: qr.on ? 1 : 0; color: qr.on ? Theme.primaryContainerFg : Theme.primary }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Txt {
                    Layout.fillWidth: true
                    text: qr.title
                    font.weight: Font.DemiBold; font.pixelSize: Theme.textSmall + 1
                    color: qr.on ? Theme.primaryContainerFg : Theme.fg
                    elide: Text.ElideRight; maximumLineCount: 1
                    verticalAlignment: Text.AlignVCenter
                }
                Txt {
                    Layout.fillWidth: true
                    visible: qr.sub !== ""
                    text: qr.sub
                    font.pixelSize: Theme.textSmall
                    color: qr.on ? Theme.alpha(Theme.primaryContainerFg, 0.75) : Theme.fgMuted
                    elide: Text.ElideRight; maximumLineCount: 1
                    verticalAlignment: Text.AlignVCenter
                }
            }
            Row { id: trail; spacing: 4; Layout.alignment: Qt.AlignVCenter }
        }
    }
    // m:ss (o h:mm:ss)
    function fmtTime(sec: real): string {
        const t = Math.max(0, Math.floor(sec));
        const h = Math.floor(t / 3600), m = Math.floor((t % 3600) / 60), ss = t % 60;
        const s2 = (ss < 10 ? "0" : "") + ss;
        return h > 0 ? h + ":" + (m < 10 ? "0" : "") + m + ":" + s2 : m + ":" + s2;
    }
    readonly property int hour: clock.date.getHours()
    // datos ya estabilizados de services/Media para el que suena; si es otro, tal cual
    readonly property bool mediaMain: !!player && player === Media.player
    readonly property string trackTitle: mediaMain ? Media.title : (player?.trackTitle ?? "")
    readonly property string trackArtist: mediaMain ? Media.artist : (player?.trackArtist ?? "")
    readonly property string trackArt: mediaMain ? Media.artUrl : (player?.trackArtUrl ?? "")

    Card {
        id: card
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 4
        width: Math.min(960, parent.width - 40)
        height: 480
        color: Theme.alpha(Theme.surface, 0.94)
        opacity: Math.min(1, win.progress * 1.6)
        scale: 0.92 + 0.08 * win.progress
        transformOrigin: Item.Top
        transform: Translate { y: (1 - win.progress) * -40 }
        focus: win.open
        Keys.onEscapePressed: Shell.dashboardOpen = false
        Keys.onLeftPressed: win.tab = Math.max(0, win.tab - 1)
        Keys.onRightPressed: win.tab = Math.min(2, win.tab + 1)

        // un clic adentro lo deja fijo aunque se haya abierto con el mouse
        MouseArea { anchors.fill: parent; onPressed: e => { Shell.dashboardHover = false; e.accepted = true; } }
        HoverHandler { id: hover }

        AccentLine {}

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 16

            // pestañas con indicador que se desliza
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 432
                implicitHeight: 40
                radius: 20
                color: Theme.surfaceHigh
                border.width: 1
                border.color: Theme.alpha(Theme.fg, 0.06)
                Rectangle {
                    readonly property real segW: (parent.width - 8) / 3
                    width: segW
                    height: parent.height - 8
                    y: 4
                    x: 4 + win.tab * segW
                    radius: height / 2
                    color: Theme.primaryContainer
                    Behavior on x { NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.1 } }
                }
                Row {
                    anchors.fill: parent
                    anchors.margins: 4
                    Repeater {
                        model: [{ i: "home", t: "Inicio" }, { i: "monitoring", t: "Rendimiento" }, { i: "widgets", t: "Widgets" }]
                        Item {
                            id: tabItem
                            required property var modelData
                            required property int index
                            readonly property bool current: win.tab === index
                            width: parent.width / 3
                            height: parent.height
                            Rectangle {
                                anchors.fill: parent
                                radius: height / 2
                                color: Theme.alpha(Theme.fg, 0.06)
                                visible: tabArea.containsMouse && !tabItem.current
                            }
                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 8
                                Icon { text: tabItem.modelData.i; size: 18; fill: tabItem.current ? 1 : 0; color: tabItem.current ? Theme.primaryContainerFg : Theme.fgMuted }
                                Txt {
                                    text: tabItem.modelData.t
                                    font.weight: Font.DemiBold
                                    color: tabItem.current ? Theme.primaryContainerFg : Theme.fg
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }
                            MouseArea { id: tabArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.tab = tabItem.index }
                        }
                    }
                }
            }

            // contenido: las tres pestañas se deslizan de lado
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                Item {
                    id: slider
                    width: parent.width * 3
                    height: parent.height
                    x: -win.tab * parent.width
                    Behavior on x { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }

                    // entrada escalonada de las tarjetas de cada pestaña (suben y aparecen)
                    Component.onCompleted: {
                        for (const row of slider.children) {
                            for (let i = 0; i < row.children.length; i++) {
                                const c = row.children[i];
                                const k = i;
                                c.opacity = Qt.binding(() => win.stage(k));
                                const t = Qt.createQmlObject("import QtQuick; Translate {}", c);
                                t.y = Qt.binding(() => (1 - win.stage(k)) * 26);
                                c.transform = [t];
                            }
                        }
                    }

                    // ------------------------------------------------ Inicio
                    RowLayout {
                        width: slider.width / 3
                        height: slider.height
                        spacing: 16

                        // saludo, hora y fecha
                        Rectangle {
                            Layout.fillHeight: true
                            Layout.preferredWidth: 280
                            radius: Theme.radiusLarge
                            border.width: 1
                            border.color: Theme.alpha(Theme.fg, 0.06)
                            gradient: Gradient {
                                GradientStop { position: 0; color: Theme.alpha(Theme.brandIndigo, 0.32) }
                                GradientStop { position: 1; color: Theme.alpha(Theme.brandViolet, 0.12) }
                            }
                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 20
                                spacing: 4
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    Icon {
                                        text: win.hour < 7 || win.hour >= 20 ? "bedtime" : win.hour < 12 ? "wb_sunny" : "wb_twilight"
                                        size: 18; fill: 1; color: Theme.primary
                                    }
                                    Txt {
                                        Layout.fillWidth: true
                                        text: (win.hour < 12 ? "Buenos días" : win.hour < 20 ? "Buenas tardes" : "Buenas noches") + (win.user ? ", " + win.user : "")
                                        font.weight: Font.DemiBold
                                        color: Theme.primary
                                        elide: Text.ElideRight; maximumLineCount: 1
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                }
                                Item { Layout.fillHeight: true }
                                RowLayout {
                                    spacing: 6
                                    Txt {
                                        text: Qt.formatDateTime(clock.date, Settings.clock.format24h ? "HH:mm" : "h:mm")
                                        font.pixelSize: 64; font.weight: Font.Black
                                        font.features: ({ "tnum": 1 })
                                    }
                                    Txt {
                                        visible: !Settings.clock.format24h
                                        Layout.alignment: Qt.AlignBottom
                                        Layout.bottomMargin: 14
                                        text: Qt.formatDateTime(clock.date, "AP")
                                        color: Theme.fgMuted; font.weight: Font.Bold
                                    }
                                }
                                // los segundos como una barrita que se llena cada minuto
                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: 4; radius: 2
                                    color: Theme.alpha(Theme.fg, 0.08)
                                    Rectangle {
                                        width: parent.width * clock.date.getSeconds() / 59
                                        height: parent.height; radius: 2
                                        color: Theme.primary
                                        Behavior on width { enabled: clock.date.getSeconds() > 0; NumberAnimation { duration: 400 } }
                                    }
                                }
                                Item { Layout.fillHeight: true }
                                Txt {
                                    Layout.fillWidth: true
                                    text: clock.date.toLocaleDateString(Theme.locale, "dddd")
                                    font.pixelSize: Theme.textLarge + 2
                                    font.weight: Font.Bold
                                    font.capitalization: Font.Capitalize
                                    elide: Text.ElideRight; maximumLineCount: 1
                                }
                                Txt {
                                    Layout.fillWidth: true
                                    text: clock.date.toLocaleDateString(Theme.locale, "d 'de' MMMM yyyy")
                                    color: Theme.fgMuted
                                    elide: Text.ElideRight; maximumLineCount: 1
                                }
                                // el clima de un vistazo (solo con ciudad configurada: sin ella no se consulta nada)
                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.topMargin: 8
                                    visible: win.weatherCity !== "" && Weather.ready
                                    spacing: 6
                                    Icon { text: Weather.icon; size: 18; fill: 1; color: Theme.primary }
                                    Txt {
                                        Layout.fillWidth: true
                                        text: Math.round(Weather.temp) + "° · " + Weather.text
                                        font.pixelSize: Theme.textSmall + 1
                                        color: Theme.fg
                                        elide: Text.ElideRight; maximumLineCount: 1
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                }
                            }
                        }

                        // calendario
                        Tile {
                            id: cal
                            property date month: new Date()
                            readonly property bool thisMonth: month.getMonth() === clock.date.getMonth() && month.getFullYear() === clock.date.getFullYear()
                            Layout.fillHeight: true
                            Layout.preferredWidth: 316
                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 6
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 4
                                    Txt {
                                        Layout.fillWidth: true
                                        Layout.leftMargin: 6
                                        text: cal.month.toLocaleDateString(Theme.locale, "MMMM yyyy")
                                        font.weight: Font.Bold
                                        font.capitalization: Font.Capitalize
                                        elide: Text.ElideRight; maximumLineCount: 1
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                    PillButton {
                                        visible: !cal.thisMonth
                                        text: "Hoy"
                                        onClicked: cal.month = new Date()
                                    }
                                    IconButton { icon: "chevron_left"; onClicked: cal.month = new Date(cal.month.getFullYear(), cal.month.getMonth() - 1, 1) }
                                    IconButton { icon: "chevron_right"; onClicked: cal.month = new Date(cal.month.getFullYear(), cal.month.getMonth() + 1, 1) }
                                }
                                Grid {
                                    Layout.alignment: Qt.AlignHCenter
                                    columns: 7
                                    columnSpacing: 4
                                    rowSpacing: 2
                                    Repeater {
                                        model: ["L", "M", "M", "J", "V", "S", "D"]
                                        Txt {
                                            required property string modelData
                                            required property int index
                                            width: 36; height: 24
                                            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                            text: modelData
                                            color: index >= 5 ? Theme.alpha(Theme.fgMuted, 0.6) : Theme.fgMuted
                                            font.pixelSize: Theme.textSmall; font.weight: Font.Bold
                                        }
                                    }
                                    Repeater {
                                        // 6 semanas desde el lunes anterior al día 1
                                        model: 42
                                        Rectangle {
                                            required property int index
                                            readonly property date first: new Date(cal.month.getFullYear(), cal.month.getMonth(), 1)
                                            readonly property int offset: (first.getDay() + 6) % 7
                                            readonly property date day: new Date(first.getFullYear(), first.getMonth(), 1 - offset + index)
                                            readonly property bool inMonth: day.getMonth() === first.getMonth()
                                            readonly property bool today: day.toDateString() === clock.date.toDateString()
                                            width: 36; height: 34; radius: 17
                                            color: today ? Theme.primary : dayArea.containsMouse ? Theme.alpha(Theme.fg, 0.08) : "transparent"
                                            Txt {
                                                anchors.centerIn: parent
                                                text: parent.day.getDate()
                                                font.weight: parent.today ? Font.Bold : Font.Normal
                                                font.features: ({ "tnum": 1 })
                                                color: parent.today ? Theme.primaryFg : parent.inMonth ? Theme.fg : Theme.alpha(Theme.fgMuted, 0.45)
                                            }
                                            MouseArea { id: dayArea; anchors.fill: parent; hoverEnabled: true }
                                        }
                                    }
                                }
                            }
                        }

                        // música
                        Tile {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            // la carátula de fondo, apagada hacia abajo para que el texto se lea
                            Image {
                                anchors.fill: parent
                                source: win.trackArt
                                fillMode: Image.PreserveAspectCrop
                                sourceSize: Qt.size(320, 320)
                                asynchronous: true
                                opacity: 0.22
                                visible: !!win.player && status === Image.Ready
                            }
                            Rectangle {
                                anchors.fill: parent
                                radius: parent.radius
                                visible: !!win.player
                                gradient: Gradient {
                                    GradientStop { position: 0; color: "transparent" }
                                    GradientStop { position: 0.75; color: Theme.alpha(Theme.surfaceContainer, 0.92) }
                                }
                            }
                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 8
                                TileHeader {
                                    icon: "music_note"
                                    title: "Música"
                                    note: win.player?.identity ?? ""
                                }
                                // nada sonando
                                ColumnLayout {
                                    visible: !win.player
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    spacing: 8
                                    Item { Layout.fillHeight: true }
                                    Rectangle {
                                        Layout.alignment: Qt.AlignHCenter
                                        implicitWidth: 72; implicitHeight: 72; radius: 36
                                        color: Theme.surfaceHigh
                                        Icon { anchors.centerIn: parent; text: "library_music"; size: 32; color: Theme.fgMuted }
                                    }
                                    Txt { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: "Nada sonando"; font.weight: Font.Bold; elide: Text.ElideRight }
                                    Txt {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        text: "Pon música en cualquier app y aparecerá aquí."
                                        color: Theme.fgMuted; font.pixelSize: Theme.textSmall
                                        wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                                    }
                                    Item { Layout.fillHeight: true }
                                }
                                // sonando
                                ColumnLayout {
                                    visible: !!win.player
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    spacing: 6
                                    Item { Layout.fillHeight: true }
                                    Rectangle {
                                        Layout.alignment: Qt.AlignHCenter
                                        implicitWidth: 112; implicitHeight: 112; radius: 20
                                        color: Theme.surfaceHigh
                                        clip: true
                                        Image { id: art; anchors.fill: parent; source: win.trackArt; sourceSize: Qt.size(224, 224); fillMode: Image.PreserveAspectCrop; asynchronous: true }
                                        Icon { anchors.centerIn: parent; visible: art.status !== Image.Ready; text: "music_note"; size: 44; color: Theme.fgMuted }
                                    }
                                    Txt {
                                        Layout.fillWidth: true
                                        Layout.topMargin: 4
                                        horizontalAlignment: Text.AlignHCenter
                                        text: win.trackTitle || "Sin título"
                                        font.weight: Font.Bold
                                        elide: Text.ElideRight; maximumLineCount: 1
                                    }
                                    Txt {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        text: win.trackArtist || win.player?.identity || ""
                                        color: Theme.fgMuted; font.pixelSize: Theme.textSmall
                                        elide: Text.ElideRight; maximumLineCount: 1
                                    }
                                    // progreso (solo del reproductor principal: es el que se sondea)
                                    RowLayout {
                                        Layout.fillWidth: true
                                        visible: win.mediaMain && Media.length > 0
                                        spacing: 8
                                        Txt { text: win.fmtTime(Media.position); color: Theme.fgMuted; font.pixelSize: 11; font.features: ({ "tnum": 1 }) }
                                        Rectangle {
                                            Layout.fillWidth: true
                                            implicitHeight: 4; radius: 2
                                            color: Theme.alpha(Theme.fg, 0.1)
                                            Rectangle {
                                                width: parent.width * Math.max(0, Math.min(1, Media.position / Math.max(1, Media.length)))
                                                height: parent.height; radius: 2
                                                color: Theme.primary
                                                Behavior on width { NumberAnimation { duration: Theme.anim } }
                                            }
                                        }
                                        Txt { text: win.fmtTime(Media.length); color: Theme.fgMuted; font.pixelSize: 11; font.features: ({ "tnum": 1 }) }
                                    }
                                    RowLayout {
                                        Layout.alignment: Qt.AlignHCenter
                                        spacing: 12
                                        IconButton { icon: "skip_previous"; enabled: win.player?.canGoPrevious ?? true; onClicked: win.player?.previous() }
                                        IconButton {
                                            icon: win.player?.isPlaying ? "pause" : "play_arrow"
                                            active: true
                                            implicitWidth: 44; implicitHeight: 44
                                            onClicked: win.player?.togglePlaying()
                                        }
                                        IconButton { icon: "skip_next"; enabled: win.player?.canGoNext ?? true; onClicked: win.player?.next() }
                                    }
                                }
                            }
                        }
                    }

                    // --------------------------------------------- Rendimiento
                    ColumnLayout {
                        x: slider.width / 3
                        width: slider.width / 3
                        height: slider.height
                        spacing: 16

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 16
                            // modelo fijo (4 tarjetas): si fuera la lista con los valores, cada lectura recreaba las
                            // tarjetas y los anillos volvían a 0 antes de llenarse otra vez
                            Repeater {
                                model: 4
                                Tile {
                                    id: gauge
                                    required property int index
                                    readonly property var modelData: [
                                        { icon: "memory", name: "Procesador", v: SysInfo.cpu, txt: "En uso ahora" },
                                        { icon: "memory_alt", name: "Memoria", v: SysInfo.ram, txt: SysInfo.ramUsedGb.toFixed(1) + " de " + SysInfo.ramTotalGb.toFixed(0) + " GB" },
                                        { icon: "hard_drive", name: "Disco", v: SysInfo.disk, txt: Math.round(SysInfo.diskUsedGb) + " de " + Math.round(SysInfo.diskTotalGb) + " GB" },
                                        { icon: "thermostat", name: "Temperatura", v: Math.min(1, SysInfo.temp / 100), txt: SysInfo.temp > 0 ? "Procesador" : "Sin sensor" },
                                    ][index]
                                    // rojo al pasar el umbral: temperatura según Personalizar → Pantalla; CPU/RAM al 85 %
                                    readonly property bool hot: index === 3 ? SysInfo.temp >= (Settings.display.tempWarn ?? 85)
                                                                            : index !== 2 && modelData.v > 0.85
                                    // en el centro del anillo: % de uso, o grados en la temperatura
                                    readonly property string centerTxt: index === 3 ? (SysInfo.temp > 0 ? Math.round(SysInfo.temp) + " °C" : "—")
                                                                                     : Math.round(shown * 100) + "%"
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    // el anillo se llena animado
                                    property real shown: 0
                                    Behavior on shown { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
                                    Component.onCompleted: shown = Qt.binding(() => win.tab === 1 ? gauge.modelData.v : 0)
                                    onShownChanged: ring.requestPaint()
                                    onHotChanged: ring.requestPaint()

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 16
                                        spacing: 8
                                        TileHeader {
                                            icon: gauge.modelData.icon
                                            title: gauge.modelData.name
                                            tone: gauge.hot ? Theme.error : Theme.primary
                                        }
                                        Item { Layout.fillHeight: true }
                                        Canvas {
                                            id: ring
                                            Layout.alignment: Qt.AlignHCenter
                                            implicitWidth: 124; implicitHeight: 124
                                            onPaint: {
                                                const g = getContext("2d");
                                                g.reset();
                                                const c = 62, r = 52;
                                                g.lineWidth = 11;
                                                g.lineCap = "round";
                                                g.strokeStyle = Theme.alpha(Theme.fg, 0.08);
                                                g.beginPath(); g.arc(c, c, r, 0.75 * Math.PI, 2.25 * Math.PI); g.stroke();
                                                const grad = g.createLinearGradient(0, 0, 124, 124);
                                                grad.addColorStop(0, Theme.brandCyan);
                                                grad.addColorStop(0.5, Theme.brandIndigo);
                                                grad.addColorStop(1, Theme.brandViolet);
                                                g.strokeStyle = gauge.hot ? Theme.error : grad;
                                                g.beginPath(); g.arc(c, c, r, 0.75 * Math.PI, 0.75 * Math.PI + 1.5 * Math.PI * Math.max(0.001, gauge.shown)); g.stroke();
                                            }
                                            Txt {
                                                anchors.centerIn: parent
                                                text: gauge.centerTxt
                                                font.pixelSize: 24; font.weight: Font.Black
                                                font.features: ({ "tnum": 1 })
                                                color: gauge.hot ? Theme.error : Theme.fg
                                            }
                                        }
                                        Item { Layout.fillHeight: true }
                                        Txt {
                                            Layout.fillWidth: true
                                            horizontalAlignment: Text.AlignHCenter
                                            text: gauge.hot ? "Alto · " + gauge.modelData.txt : gauge.modelData.txt
                                            color: gauge.hot ? Theme.error : Theme.fgMuted
                                            font.pixelSize: Theme.textSmall
                                            elide: Text.ElideRight; maximumLineCount: 1
                                        }
                                    }
                                }
                            }
                        }

                        // historial de CPU
                        Tile {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 112
                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 6
                                TileHeader {
                                    icon: "show_chart"
                                    title: "Procesador · últimos 45 s"
                                    note: Math.round(SysInfo.cpu * 100) + "% ahora"
                                }
                                Canvas {
                                    id: spark
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    property var data: SysInfo.cpuHistory
                                    onDataChanged: requestPaint()
                                    onWidthChanged: requestPaint()
                                    onPaint: {
                                        const g = getContext("2d");
                                        g.reset();
                                        const w = width, h = height, n = 30;
                                        // guías al 50 % y al 100 %
                                        g.strokeStyle = Theme.alpha(Theme.fg, 0.07);
                                        g.lineWidth = 1;
                                        for (const f of [0, 0.5]) { g.beginPath(); g.moveTo(0, Math.round(h * f) + 0.5); g.lineTo(w, Math.round(h * f) + 0.5); g.stroke(); }
                                        const d = data;
                                        if (d.length < 2) return;
                                        const step = w / (n - 1);
                                        const x0 = w - (d.length - 1) * step;
                                        const grad = g.createLinearGradient(0, 0, w, 0);
                                        grad.addColorStop(0, Theme.brandCyan);
                                        grad.addColorStop(1, Theme.brandViolet);
                                        g.beginPath();
                                        d.forEach((v, i) => { const x = x0 + i * step, y = h - v * (h - 2) - 1; i ? g.lineTo(x, y) : g.moveTo(x, y); });
                                        g.lineWidth = 2.5; g.strokeStyle = grad; g.lineJoin = "round"; g.stroke();
                                        g.lineTo(w, h); g.lineTo(x0, h); g.closePath();
                                        g.globalAlpha = 0.16; g.fillStyle = grad; g.fill();
                                    }
                                }
                            }
                        }
                    }

                    // ------------------------------------------------- Widgets
                    RowLayout {
                        x: (slider.width / 3) * 2
                        width: slider.width / 3
                        height: slider.height
                        spacing: 16

                        // Clima (estrictamente opt-in; sin ciudad no hace llamadas externas)
                        Tile {
                            Layout.fillHeight: true
                            Layout.preferredWidth: 272
                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 8
                                TileHeader {
                                    icon: win.weatherCity !== "" && Weather.ready ? Weather.icon : "partly_cloudy_day"
                                    title: win.weatherCity !== "" ? win.weatherCity : "Clima"
                                }
                                // sin ciudad
                                ColumnLayout {
                                    visible: win.weatherCity === ""
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    spacing: 8
                                    Item { Layout.fillHeight: true }
                                    Rectangle {
                                        Layout.alignment: Qt.AlignHCenter
                                        implicitWidth: 64; implicitHeight: 64; radius: 32
                                        color: Theme.surfaceHigh
                                        Icon { anchors.centerIn: parent; text: "location_off"; size: 28; color: Theme.fgMuted }
                                    }
                                    Txt { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: "Clima desactivado"; font.weight: Font.Bold; elide: Text.ElideRight }
                                    Txt {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight
                                        font.pixelSize: Theme.textSmall
                                        color: Theme.fgMuted
                                        text: "Sin ciudad configurada no se consulta ningún servicio externo."
                                    }
                                    Item { Layout.fillHeight: true }
                                    PillButton {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: "Configurar ciudad"
                                        icon: "location_on"
                                        primary: true
                                        onClicked: { Shell.dashboardOpen = false; Shell.personalizePage("lock"); }
                                    }
                                }
                                // con ciudad
                                ColumnLayout {
                                    visible: win.weatherCity !== ""
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    spacing: 4
                                    Item { Layout.fillHeight: true }
                                    RowLayout {
                                        spacing: 10
                                        Icon { text: Weather.ready ? Weather.icon : "cloud_sync"; size: 44; fill: 1; color: Theme.primary }
                                        Txt {
                                            text: Weather.ready ? Math.round(Weather.temp) + "°" : "…"
                                            font.pixelSize: 54
                                            font.weight: Font.Black
                                            font.features: ({ "tnum": 1 })
                                            color: Theme.fg
                                        }
                                    }
                                    Txt {
                                        Layout.fillWidth: true
                                        text: Weather.ready ? Weather.text : "Consultando pronóstico…"
                                        font.weight: Font.DemiBold
                                        color: Theme.primary
                                        elide: Text.ElideRight; maximumLineCount: 1
                                    }
                                    Txt {
                                        Layout.fillWidth: true
                                        visible: Weather.ready
                                        text: "Sensación " + Math.round(Weather.feels) + "° · mín. " + Math.round(Weather.low) + "° · máx. " + Math.round(Weather.high) + "°"
                                        font.pixelSize: Theme.textSmall
                                        color: Theme.fgMuted
                                        elide: Text.ElideRight; maximumLineCount: 1
                                    }
                                    Item { Layout.fillHeight: true }
                                    PillButton {
                                        text: "Cambiar ciudad"
                                        icon: "edit_location"
                                        onClicked: { Shell.dashboardOpen = false; Shell.personalizePage("lock"); }
                                    }
                                }
                            }
                        }

                        // Estado rápido: actualizaciones, Modo Juego y salud del sistema
                        Tile {
                            Layout.fillHeight: true
                            Layout.preferredWidth: 304
                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 8
                                TileHeader { icon: "health_and_safety"; title: "Estado rápido" }
                                QuickRow {
                                    Layout.topMargin: 4
                                    icon: "system_update_alt"
                                    title: Updates.count > 0 ? Updates.count + " actualizaciones" : "Sistema al día"
                                    sub: Updates.updating ? "Actualizando…" : Updates.count > 0 ? "Listas para instalar" : "Actualizador con registro"
                                    clickable: true
                                    onClicked: { Shell.dashboardOpen = false; Updates.dialogOpen = true; }
                                    Icon { text: "chevron_right"; size: 20; color: Theme.fgMuted }
                                }
                                QuickRow {
                                    icon: "sports_esports"
                                    title: Shell.gameMode ? "Modo Juego activo" : "Modo Juego"
                                    sub: Shell.gameMode ? "Rendimiento al máximo" : "Libera memoria y quita distracciones"
                                    on: Shell.gameMode
                                    Toggle { checked: Shell.gameMode; onToggled: c => Shell.setGameMode(c) }
                                }
                                QuickRow {
                                    icon: "shield"
                                    title: "Salud y Snapper"
                                    sub: "Revisa el sistema y los respaldos"
                                    clickable: true
                                    onClicked: { Shell.dashboardOpen = false; Shell.personalizePage("health"); }
                                    Icon { text: "chevron_right"; size: 20; color: Theme.fgMuted }
                                }
                                Item { Layout.fillHeight: true }
                            }
                        }

                        // Notas rápidas persistentes (sin servicios extra)
                        Tile {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 10
                                TileHeader {
                                    icon: "sticky_note_2"
                                    title: "Notas rápidas"
                                    note: noteEdit.text.length > 0 ? noteEdit.text.length + " caracteres" : "Se guardan solas"
                                }
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: Theme.radius
                                    color: Theme.surface
                                    border.width: 1
                                    border.color: noteEdit.activeFocus ? Theme.primary : Theme.outlineVariant
                                    Behavior on border.color { ColorAnimation { duration: Theme.animFast } }
                                    clip: true
                                    Flickable {
                                        anchors.fill: parent
                                        anchors.margins: 12
                                        contentWidth: width
                                        contentHeight: noteEdit.implicitHeight
                                        clip: true
                                        TextEdit {
                                            id: noteEdit
                                            width: parent.width
                                            height: Math.max(parent.height, implicitHeight)
                                            text: win.noteText
                                            color: Theme.fg
                                            font.family: Theme.font
                                            font.pixelSize: Theme.textNormal
                                            wrapMode: TextEdit.Wrap
                                            selectByMouse: true
                                            onTextChanged: {
                                                if (text !== win.noteText) {
                                                    win.noteText = text;
                                                    noteSaveTimer.restart();
                                                }
                                            }
                                        }
                                        Txt {
                                            visible: noteEdit.text.length === 0 && !noteEdit.activeFocus
                                            width: parent.width
                                            text: "Escribe un recordatorio rápido…"
                                            color: Theme.fgMuted
                                            font.pixelSize: Theme.textSmall + 1
                                            elide: Text.ElideRight; maximumLineCount: 1
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
