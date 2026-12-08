import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import Quickshell.Services.Mpris
import qs.services
import qs.components

// Un widget del escritorio: reloj, clima, notas, uso del PC o batería y Bluetooth. Se arrastra para moverlo (la
// posición se guarda como fracción de la pantalla al soltarlo) y se quita con la «×» que aparece al pasar el mouse
// (o con clic derecho). Viven en Settings.appearance.desktopWidgets.
Rectangle {
    id: w
    required property var data_           // {id, type, x, y, text}
    required property Item area
    signal menu(var data, real x, real y)
    signal removeRequested(string id)

    readonly property string type: data_.type
    readonly property bool clock: type === "clock"
    // reloj: estilo «bloqueo» (como la pantalla de bloqueo, por defecto) o «fino»; tamaño s/m/l; fecha sí/no
    readonly property string clockStyle: data_.style ?? "bloqueo"
    readonly property real clockScale: ({ s: 0.75, m: 1, l: 1.3 })[data_.size ?? "m"] ?? 1
    readonly property bool clockDate: data_.showDate ?? true
    width: clock ? Math.max(200, clockBox.implicitWidth + 40) : type === "notes" ? 260 : type === "sysmon" ? 272
         : type === "media" ? 340 : type === "calendar" ? 300 : type === "apps" ? appsGrid.implicitWidth + 32 : 292
    height: clock ? clockBox.implicitHeight + 24 : type === "calendar" ? calCol.implicitHeight + 32
          : type === "media" ? 128 : type === "apps" ? appsCol.implicitHeight + 32 : type === "notes" ? 220 : type === "sysmon" ? 152 : type === "battery" ? batteryCol.implicitHeight + 32 : 128
    x: Math.round(Math.max(0, Math.min(1, data_.x ?? 0.7)) * Math.max(1, area.width - width))
    y: Math.round(Math.max(0, Math.min(1, data_.y ?? 0.1)) * Math.max(1, area.height - height))
    radius: Theme.radius + 4
    // el reloj va sin fondo (solo la hora grande sobre el fondo de pantalla)
    color: clock ? "transparent" : Theme.alpha(Theme.panelBase, Theme.glassOpacity("panels"))
    border.width: clock ? 0 : 1
    border.color: Theme.alpha(Theme.fg, 0.08)

    // al aparecer se asienta como una gota (escala + opacidad); al pasar el mouse se levanta un poco
    property real pop: 0
    NumberAnimation on pop { from: 0; to: 1; duration: Theme.animSlow; easing.type: Theme.easeOpen; running: true }
    opacity: Math.min(1, pop)
    transform: Scale { origin.x: w.width / 2; origin.y: w.height / 2; xScale: 0.86 + 0.14 * w.pop; yScale: 0.86 + 0.14 * w.pop }
    scale: hov.hovered && !drag.active && !w.clock && Theme.animMult > 0 ? 1.025 : 1
    Behavior on scale { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutBack } }

    function save(fields: var): void {
        const list = (Settings.appearance.desktopWidgets ?? []).map(o => o.id === w.data_.id ? Object.assign({}, o, fields) : o);
        Settings.set("appearance", "desktopWidgets", list);
    }

    // mover: al soltar se guarda la posición (x, y) como fracción de la pantalla, así no vuelve a su lugar
    // de antes aunque cambie la resolución
    function savePosition(): void {
        const fx = Math.max(0, Math.min(1, w.x / Math.max(1, w.area.width - w.width)));
        const fy = Math.max(0, Math.min(1, w.y / Math.max(1, w.area.height - w.height)));
        if (Math.abs(fx - (w.data_.x ?? -1)) < 0.0005 && Math.abs(fy - (w.data_.y ?? -1)) < 0.0005) return;
        w.save({ x: fx, y: fy });
    }
    DragHandler {
        id: drag
        target: w
        enabled: w.type !== "notes" || !note.activeFocus
        xAxis.minimum: 0; xAxis.maximum: w.area.width - w.width
        yAxis.minimum: 0; yAxis.maximum: w.area.height - w.height
        onActiveChanged: if (!active) w.savePosition()
        onCanceled: w.savePosition()
    }
    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: (p) => w.menu(w.data_, w.x + p.position.x, w.y + p.position.y)
    }
    HoverHandler { id: hov; cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.ArrowCursor }

    // quitar: «×» en la esquina al pasar el mouse
    Item {
        z: 20
        width: 36; height: 36
        anchors.top: parent.top; anchors.right: parent.right
        anchors.topMargin: -8; anchors.rightMargin: -8
        visible: opacity > 0
        opacity: (hov.hovered || closeArea.containsMouse) && !drag.active ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
        Rectangle {
            anchors.centerIn: parent
            width: 28; height: 28; radius: 14
            color: closeArea.containsMouse ? Theme.error : Theme.surfaceHighest
            border.width: 1; border.color: Theme.alpha(Theme.fg, 0.12)
            Icon { anchors.centerIn: parent; text: "close"; size: 16; color: closeArea.containsMouse ? Theme.surface : Theme.fg }
        }
        MouseArea {
            id: closeArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: w.removeRequested(w.data_.id)
        }
    }

    // ------------------------------------------------------------ reloj
    Column {
        id: clockBox
        visible: w.clock
        anchors.centerIn: parent
        spacing: Math.round(4 * w.clockScale)

        // «bloqueo»: horas gruesas en el acento y minutos al lado; cada dígito rueda al cambiar
        Row {
            visible: w.clockStyle === "bloqueo"
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Math.round(10 * w.clockScale)
            Row {
                Repeater {
                    model: 2
                    RollDigit {
                        required property int index
                        ch: Qt.formatDateTime(widgetClock.date, Settings.clock.format24h ? "HH" : "hh").charAt(index)
                        color: Theme.primary
                        font.family: Theme.font
                        font.pixelSize: Math.round(112 * w.clockScale)
                        font.weight: Font.Black
                        font.letterSpacing: -3
                        font.features: { "tnum": 1 }
                    }
                }
            }
            Column {
                anchors.top: parent.top
                anchors.topMargin: Math.round(16 * w.clockScale)
                spacing: 4
                Row {
                    Repeater {
                        model: 2
                        RollDigit {
                            required property int index
                            ch: Qt.formatDateTime(widgetClock.date, "mm").charAt(index)
                            color: "white"
                            font.family: Theme.font
                            font.pixelSize: Math.round(56 * w.clockScale)
                            font.weight: Font.Black
                            font.letterSpacing: -2
                            font.features: { "tnum": 1 }
                        }
                    }
                }
                Txt {
                    visible: !Settings.clock.format24h
                    text: widgetClock.date.getHours() < 12 ? "AM" : "PM"
                    font.pixelSize: Math.round(20 * w.clockScale)
                    font.weight: Font.Black
                    color: "white"
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }
        // «fino»: la hora en una línea, delgada
        Txt {
            visible: w.clockStyle === "fino"
            anchors.horizontalCenter: parent.horizontalCenter
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            text: Qt.formatTime(widgetClock.date, Settings.clock.format24h ? "HH:mm" : "h:mm AP")
            font.pixelSize: Math.round(84 * w.clockScale); font.weight: Font.Light
            color: "white"; elide: Text.ElideRight
            style: Text.Raised; styleColor: Qt.rgba(0, 0, 0, 0.25)
        }
        Txt {
            visible: w.clockDate
            anchors.horizontalCenter: parent.horizontalCenter
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            text: w.clockStyle === "bloqueo"
                ? widgetClock.date.toLocaleDateString(Theme.locale, "dddd • d MMM").toUpperCase()
                : Theme.locale.toString(widgetClock.date, "dddd d 'de' MMMM")
            font.pixelSize: Math.round((w.clockStyle === "bloqueo" ? 16 : 20) * w.clockScale)
            font.weight: w.clockStyle === "bloqueo" ? Font.Bold : Font.Medium
            font.letterSpacing: w.clockStyle === "bloqueo" ? 1 : 0
            color: Qt.rgba(1, 1, 1, 0.85); elide: Text.ElideRight
            style: Text.Raised; styleColor: Qt.rgba(0, 0, 0, 0.25)
        }
    }
    SystemClock {
        id: widgetClock
        precision: SystemClock.Minutes
        enabled: w.clock
    }

    // ------------------------------------------------------------ clima
    Component.onCompleted: if (w.type === "weather") Weather.refresh()
    Timer { interval: 30 * 60 * 1000; repeat: true; running: w.type === "weather" && !Shell.locked && !Shell.gameMode; onTriggered: Weather.refresh() }
    RowLayout {
        visible: w.type === "weather"
        anchors.fill: parent; anchors.margins: 20
        spacing: 16
        Icon { text: Weather.ready ? Weather.icon : "cloud_off"; size: 56; fill: 1; color: Theme.primary }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4
            Txt { Layout.fillWidth: true; text: Weather.ready ? Math.round(Weather.temp) + "°" : "--"; font.pixelSize: 40; font.weight: Font.Bold; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
            Txt { Layout.fillWidth: true; text: Weather.ready ? Weather.text : (Settings.lock.city ?? "") ? "Sin datos del clima" : "Toca para elegir tu ciudad"; color: Theme.fgMuted; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
            Txt {
                Layout.fillWidth: true
                visible: (Settings.lock.city ?? "") !== ""
                text: Settings.lock.cityLabel || Settings.lock.city || ""
                color: Theme.fgMuted; font.pixelSize: Theme.textSmall; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
            }
            Txt {
                Layout.fillWidth: true
                visible: Weather.ready
                text: "Máx " + Math.round(Weather.high) + "°  ·  Mín " + Math.round(Weather.low) + "°"
                color: Theme.fgMuted; font.pixelSize: Theme.textSmall; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
            }
        }
    }

    // sin ciudad: un toque abre Personalizar → Bloqueo, donde está el buscador de ciudades
    HoverHandler {
        enabled: w.type === "weather" && !(Settings.lock.city ?? "")
        cursorShape: Qt.PointingHandCursor
    }
    TapHandler {
        enabled: w.type === "weather" && !(Settings.lock.city ?? "")
        onTapped: Shell.personalizePage("lock")
    }

    // ------------------------------------------------------------ notas
    ColumnLayout {
        visible: w.type === "notes"
        anchors.fill: parent; anchors.margins: 16
        spacing: 8
        RowLayout {
            Layout.fillWidth: true
            Icon { text: "sticky_note_2"; size: 20; fill: 1; color: Theme.primary }
            Txt { Layout.fillWidth: true; text: "Notas"; font.weight: Font.Bold; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
        }
        Flickable {
            Layout.fillWidth: true; Layout.fillHeight: true
            contentHeight: note.implicitHeight
            clip: true
            TextEdit {
                id: note
                width: parent.width
                text: w.data_.text ?? ""
                wrapMode: TextEdit.Wrap
                color: Theme.fg
                font.family: Theme.font; font.pixelSize: Theme.textNormal + 1
                selectionColor: Theme.alpha(Theme.primary, 0.4)
                onTextChanged: if (activeFocus) noteSave.restart()
                Txt {
                    width: parent.width
                    visible: !note.text && !note.activeFocus
                    text: "Escribe algo para no olvidarlo…"
                    color: Theme.fgMuted; font.pixelSize: Theme.textNormal + 1
                    wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                }
            }
            TapHandler { onTapped: note.forceActiveFocus() }
        }
    }
    Timer { id: noteSave; interval: 800; onTriggered: w.save({ text: note.text }) }

    // ------------------------------------------------------------ uso del PC
    ColumnLayout {
        visible: w.type === "sysmon"
        anchors.fill: parent; anchors.margins: 16
        spacing: 8
        Component.onCompleted: if (w.type === "sysmon") SysInfo.users++
        Component.onDestruction: if (w.type === "sysmon") SysInfo.users--
        Repeater {
            model: [{ t: "Procesador", v: SysInfo.cpu, i: "memory" }, { t: "Memoria", v: SysInfo.ram, i: "memory_alt" },
                    { t: "Disco", v: SysInfo.disk, i: "hard_drive" }]
            ColumnLayout {
                required property var modelData
                Layout.fillWidth: true
                spacing: 4
                RowLayout {
                    Layout.fillWidth: true
                    Icon { text: modelData.i; size: 16; color: Theme.fgMuted }
                    Txt { Layout.fillWidth: true; text: modelData.t; font.pixelSize: Theme.textSmall + 1; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
                    Txt { text: Math.round(modelData.v * 100) + " %"; font.pixelSize: Theme.textSmall + 1; font.weight: Font.Bold; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
                }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 6; radius: 3; color: Theme.alpha(Theme.fg, 0.1)
                    Rectangle {
                        width: parent.width * Math.min(1, modelData.v); height: parent.height; radius: 3
                        color: modelData.v > 0.85 ? Theme.error : Theme.primary
                        Behavior on width { NumberAnimation { duration: 400 } }
                    }
                }
            }
        }
    }

    // ------------------------------------------------------------ batería y Bluetooth
    // La batería del portátil (UPower) y la de los periféricos conectados por Bluetooth que la informan.
    readonly property var lapBattery: UPower.displayDevice
    readonly property bool hasLapBattery: lapBattery?.isLaptopBattery ?? false
    ColumnLayout {
        id: batteryCol
        visible: w.type === "battery"
        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
        anchors.margins: 16
        spacing: 8
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Icon { text: "battery_charging_full"; size: 20; fill: 1; color: Theme.primary }
            Txt { Layout.fillWidth: true; text: "Batería"; font.weight: Font.Bold; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
        }
        Repeater {
            model: {
                if (w.type !== "battery") return [];
                const out = [];
                if (w.hasLapBattery) {
                    const plugged = !UPower.onBattery;
                    const full = w.lapBattery.state === UPowerDeviceState.FullyCharged || (plugged && w.lapBattery.percentage >= 0.99);
                    out.push({ i: plugged ? "battery_charging_full" : "laptop",
                               t: plugged ? (full ? "Este equipo (enchufado)" : "Este equipo (cargando)") : "Este equipo",
                               v: w.lapBattery.percentage });
                }
                for (const d of Bt.connected)
                    if (d.batteryAvailable) out.push({ i: "bluetooth_connected", t: d.name || "Dispositivo", v: d.battery });
                return out;
            }
            ColumnLayout {
                required property var modelData
                Layout.fillWidth: true
                spacing: 4
                RowLayout {
                    Layout.fillWidth: true
                    Icon { text: modelData.i; size: 16; color: Theme.fgMuted }
                    Txt { Layout.fillWidth: true; text: modelData.t; font.pixelSize: Theme.textSmall + 1; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
                    Txt { text: Math.round(modelData.v * 100) + " %"; font.pixelSize: Theme.textSmall + 1; font.weight: Font.Bold; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
                }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 6; radius: 3; color: Theme.alpha(Theme.fg, 0.1)
                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, modelData.v)); height: parent.height; radius: 3
                        color: modelData.v < 0.2 ? Theme.error : Theme.primary
                        Behavior on width { NumberAnimation { duration: 400 } }
                    }
                }
            }
        }
        Txt {
            Layout.fillWidth: true
            visible: w.type === "battery" && !w.hasLapBattery && !Bt.connected.some(d => d.batteryAvailable)
            text: "Sin batería ni periféricos Bluetooth que informen su carga."
            color: Theme.fgMuted; font.pixelSize: Theme.textSmall
            wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
        }
    }

    // ------------------------------------------------------------ calendario del mes
    property int monthOffset: 0
    readonly property date calBase: { const d = new Date(widgetClock.date); d.setDate(1); d.setMonth(d.getMonth() + w.monthOffset); return d; }
    ColumnLayout {
        id: calCol
        visible: w.type === "calendar"
        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
        anchors.margins: 16
        spacing: 8
        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            Txt {
                Layout.fillWidth: true
                text: { const t = Theme.locale.toString(w.calBase, "MMMM yyyy"); return t.charAt(0).toUpperCase() + t.slice(1); }
                font.weight: Font.Bold; font.pixelSize: Theme.textNormal + 1
                elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
            }
            IconButton { icon: "chevron_left"; iconSize: 18; implicitWidth: 36; implicitHeight: 36; onClicked: w.monthOffset-- }
            IconButton { icon: "today"; iconSize: 18; implicitWidth: 36; implicitHeight: 36; visible: w.monthOffset !== 0; onClicked: w.monthOffset = 0 }
            IconButton { icon: "chevron_right"; iconSize: 18; implicitWidth: 36; implicitHeight: 36; onClicked: w.monthOffset++ }
        }
        GridLayout {
            Layout.fillWidth: true
            columns: 7
            rowSpacing: 2; columnSpacing: 2
            Repeater {
                model: ["L", "M", "M", "J", "V", "S", "D"]
                Txt {
                    required property string modelData
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    text: modelData; color: Theme.fgMuted; font.pixelSize: Theme.textSmall; font.weight: Font.Bold
                    elide: Text.ElideRight
                }
            }
            Repeater {
                // 6 semanas desde el lunes de la semana del día 1
                model: w.type === "calendar" ? 42 : 0
                Rectangle {
                    id: day
                    required property int index
                    readonly property date d: { const b = new Date(w.calBase); const lead = (b.getDay() + 6) % 7; b.setDate(1 - lead + index); return b; }
                    readonly property bool inMonth: d.getMonth() === w.calBase.getMonth()
                    readonly property bool today: d.toDateString() === widgetClock.date.toDateString()
                    Layout.fillWidth: true
                    implicitHeight: 32
                    radius: Theme.radiusSmall
                    color: today ? Theme.primary : "transparent"
                    Txt {
                        anchors.fill: parent
                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                        text: day.d.getDate()
                        color: day.today ? Theme.primaryFg : day.inMonth ? Theme.fg : Theme.alpha(Theme.fgMuted, 0.5)
                        font.weight: day.today ? Font.Bold : Font.Normal
                        font.pixelSize: Theme.textSmall + 1
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    // ------------------------------------------------------------ música (MPRIS)
    readonly property var mediaPlayer: Media.player ?? Mpris.players.values[0] ?? null
    RowLayout {
        visible: w.type === "media"
        anchors.fill: parent; anchors.margins: 16
        spacing: 14
        Rectangle {
            Layout.preferredWidth: 96; Layout.preferredHeight: 96
            radius: Theme.radius
            color: Theme.surfaceHigh
            clip: true
            Image {
                anchors.fill: parent
                visible: Media.artUrl !== ""
                source: Media.artUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize: Qt.size(192, 192)
            }
            Icon { anchors.centerIn: parent; visible: Media.artUrl === ""; text: "music_note"; size: 40; color: Theme.fgMuted }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Txt {
                Layout.fillWidth: true
                text: w.mediaPlayer ? (Media.title || "Sin título") : "Nada sonando"
                font.weight: Font.Bold; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
            }
            Txt {
                Layout.fillWidth: true
                text: w.mediaPlayer ? (Media.artist || w.mediaPlayer.identity || "") : "Pon música en el navegador o en una app"
                color: Theme.fgMuted; font.pixelSize: Theme.textSmall
                elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
            }
            RowLayout {
                Layout.topMargin: 4
                spacing: 4
                enabled: !!w.mediaPlayer
                opacity: enabled ? 1 : 0.4
                IconButton { icon: "skip_previous"; implicitWidth: 36; implicitHeight: 36; onClicked: w.mediaPlayer?.previous() }
                IconButton {
                    icon: w.mediaPlayer?.isPlaying ? "pause" : "play_arrow"
                    active: true
                    implicitWidth: 42; implicitHeight: 42
                    onClicked: w.mediaPlayer?.togglePlaying()
                }
                IconButton { icon: "skip_next"; implicitWidth: 36; implicitHeight: 36; onClicked: w.mediaPlayer?.next() }
            }
        }
    }

    // ------------------------------------------------------------ apps favoritas (las fijadas en el dock)
    ColumnLayout {
        id: appsCol
        visible: w.type === "apps"
        anchors.left: parent.left; anchors.top: parent.top
        anchors.margins: 16
        spacing: 8
        Txt { text: "Apps favoritas"; font.weight: Font.Bold; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter; Layout.maximumWidth: appsGrid.implicitWidth }
        Grid {
            id: appsGrid
            columns: 4
            spacing: 8
            Repeater {
                model: w.type === "apps" ? (Settings.dock.pinned ?? []).slice(0, 8) : []
                Rectangle {
                    id: fav
                    required property string modelData
                    readonly property var app: Apps.all.find(a => a.id === modelData) ?? null
                    visible: !!app
                    width: 56; height: 56
                    radius: Theme.radius
                    color: favArea.containsMouse ? Theme.alpha(Theme.fg, 0.10) : "transparent"
                    Behavior on color { ColorAnimation { duration: Theme.animFast } }
                    AppIcon {
                        anchors.centerIn: parent
                        name: fav.app?.icon ?? fav.modelData
                        size: 36
                        scale: favArea.pressed ? 0.88 : favArea.containsMouse ? 1.12 : 1
                        Behavior on scale { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutBack } }
                    }
                    MouseArea {
                        id: favArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (fav.app) Apps.launch(fav.app)
                    }
                }
            }
        }
    }
}
