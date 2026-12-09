import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Services.UPower
import Quickshell.Services.Mpris
import qs.services
import qs.components

// Un widget del escritorio: reloj, clima, notas, uso del PC o batería y Bluetooth. Se arrastra para moverlo (la
// posición se guarda como fracción de la pantalla al soltarlo), se agranda o achica desde los bordes y esquinas
// (zoom) y se quita con la «×» que aparece al pasar el mouse (o con clic derecho). Fijado (pinned), no se mueve ni
// cambia de tamaño. Viven en Settings.appearance.desktopWidgets.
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
    readonly property real clockScale: ({ s: 0.75, m: 1, l: 1.3, xl: 1.65 })[data_.size ?? "m"] ?? 1
    readonly property bool clockDate: data_.showDate ?? true
    // letra (moderna = la del sistema, mono, clásica) y color de la hora (acento o blanco)
    readonly property string clockFont: ({ mono: "JetBrainsMono Nerd Font Mono", clasica: "DejaVu Serif" })[data_.font ?? ""] ?? Theme.font
    readonly property color clockAccent: (data_.color ?? "accent") === "white" ? "white" : w.wAccent

    // --- personalización por instancia (Personalizar → Widgets) ---
    // acento propio: un #RRGGBB a mano; si no, el acento del sistema
    readonly property color wAccent: {
        const a = data_.accent ?? "accent";
        return /^#[0-9a-fA-F]{6}$/.test(a) ? a : Theme.primary;
    }
    // tamaño del widget (el reloj usa clockScale; los demás escalan su caja)
    readonly property real sizeMult: clock ? 1 : (({ s: 0.85, m: 1, l: 1.2, xl: 1.4 })[data_.size ?? "m"] ?? 1)
    // estilo de tarjeta: glass (vidrio) | solid (sólido) | none (sin fondo); y su opacidad
    readonly property string cardStyle: data_.cardStyle ?? "glass"
    readonly property real cardOpacity: Math.max(0.3, Math.min(1, data_.opacity ?? 1))
    // clima: unidad °C (por defecto) o °F
    readonly property bool fahrenheit: (data_.unit ?? "c") === "f"
    function temp(c: real): int { return Math.round(w.fahrenheit ? c * 9 / 5 + 32 : c); }
    readonly property string deg: w.fahrenheit ? "°F" : "°"

    // fijado: sin arrastre ni cambio de tamaño
    readonly property bool pinned: data_.pinned ?? false
    // zoom: el tamaño elegido desde los bordes (todo el contenido escala igual); mientras se arrastra, liveZoom
    readonly property real minZoom: 0.6
    readonly property real maxZoom: 2.2
    property real liveZoom: -1
    readonly property real zoom: liveZoom > 0 ? liveZoom : Math.max(minZoom, Math.min(maxZoom, data_.zoom ?? 1))
    readonly property real baseW: clock ? Math.max(200, clockBox.implicitWidth + 40) : Math.round(sizeMult * (type === "notes" ? 260 : type === "sysmon" ? 272
         : type === "media" ? 340 : type === "calendar" ? 300 : type === "mascota" ? 184 : type === "apps" ? appsGrid.implicitWidth + 32 : 292))
    readonly property real baseH: clock ? clockBox.implicitHeight + 24 : Math.round(sizeMult * (type === "calendar" ? calCol.implicitHeight + 32
          : type === "media" ? 128 : type === "apps" ? appsCol.implicitHeight + 32 : type === "notes" ? 220 : type === "sysmon" ? 152 : type === "battery" ? batteryCol.implicitHeight + 32 : type === "mascota" ? 204 : 128))
    width: Math.round(baseW * zoom)
    height: Math.round(baseH * zoom)
    x: homeX
    y: homeY
    readonly property real homeX: Math.round(Math.max(0, Math.min(1, data_.x ?? 0.7)) * Math.max(1, area.width - width))
    readonly property real homeY: Math.round(Math.max(0, Math.min(1, data_.y ?? 0.1)) * Math.max(1, area.height - height))
    radius: Theme.radius + 4
    // el reloj va sin fondo (solo la hora grande sobre el fondo de pantalla); los demás según cardStyle/opacidad
    color: clock || cardStyle === "none" ? "transparent"
         : cardStyle === "solid" ? Theme.alpha(Theme.surfaceContainer, w.cardOpacity)
         : Theme.alpha(Theme.panelBase, Theme.glassOpacity("panels") * w.cardOpacity)
    border.width: clock || cardStyle === "none" ? 0 : 1
    border.color: Theme.alpha(Theme.fg, 0.08)

    // al aparecer se asienta como una gota (escala + opacidad); al pasar el mouse se levanta un poco
    // Solo el widget recién agregado (su id lleva la hora en que se creó).
    readonly property bool fresh: { const t = Number(String(data_.id ?? "").replace(/^[A-Za-z]+/, "")); return t > 0 && Date.now() - t < 2000; }
    property real pop: fresh ? 0 : 1
    NumberAnimation on pop { from: 0; to: 1; duration: Theme.animSlow; easing.type: Theme.easeOpen; running: w.fresh }
    opacity: Math.min(1, pop)
    transform: Scale { origin.x: w.width / 2; origin.y: w.height / 2; xScale: 0.86 + 0.14 * w.pop; yScale: 0.86 + 0.14 * w.pop }
    scale: hov.hovered && !drag.active && !w.resizing && !w.clock && Theme.animMult > 0 ? 1.025 : 1
    Behavior on scale { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutBack } }

    readonly property var lapBattery: UPower.displayDevice
    readonly property bool hasLapBattery: lapBattery?.isLaptopBattery ?? false
    readonly property var mediaPlayer: Media.player ?? Mpris.players.values[0] ?? null

    function save(fields: var): void {
        const list = (Settings.appearance.desktopWidgets ?? []).map(o => o.id === w.data_.id ? Object.assign({}, o, fields) : o);
        Settings.set("appearance", "desktopWidgets", list);
    }

    // mover: al soltar se guarda la posición (x, y) como fracción de la pantalla, así no vuelve a su lugar
    // de antes aunque cambie la resolución
    function savePosition(): void {
        const fx = Math.max(0, Math.min(1, w.x / Math.max(1, w.area.width - w.width)));
        const fy = Math.max(0, Math.min(1, w.y / Math.max(1, w.area.height - w.height)));
        if (Math.abs(fx - (w.data_.x ?? -1)) >= 0.0005 || Math.abs(fy - (w.data_.y ?? -1)) >= 0.0005) w.save({ x: fx, y: fy });
        // el arrastre rompe el enlace de x/y: se recupera para seguir a la posición guardada (y a la resolución)
        w.x = Qt.binding(() => w.homeX); w.y = Qt.binding(() => w.homeY);
    }
    DragHandler {
        id: drag
        target: w
        enabled: !w.pinned && !w.resizing && (w.type !== "notes" || !note.activeFocus)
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
        opacity: (hov.hovered || closeArea.containsMouse) && !drag.active && !w.resizing && !w.pinned ? 1 : 0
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

    // ------------------------------------------------------------ tamaño desde bordes y esquinas
    // Asas pequeñas, solo al pasar el mouse y sin fijar. El zoom se guarda al soltar, con la posición.
    property bool resizing: false
    property int handlesHovered: 0
    readonly property bool showHandles: !w.pinned && (hov.hovered || w.handlesHovered > 0 || w.resizing) && !drag.active
    function saveZoom(): void {
        const fx = Math.max(0, Math.min(1, w.x / Math.max(1, w.area.width - w.width)));
        const fy = Math.max(0, Math.min(1, w.y / Math.max(1, w.area.height - w.height)));
        const z = Math.round(w.zoom * 100) / 100;
        w.save({ zoom: z, x: fx, y: fy });
        w.liveZoom = -1;
        w.x = Qt.binding(() => w.homeX); w.y = Qt.binding(() => w.homeY);
    }
    Repeater {
        // sx/sy: -1 izquierda/arriba, 1 derecha/abajo, 0 sin ese eje
        model: [{ sx: -1, sy: -1 }, { sx: 0, sy: -1 }, { sx: 1, sy: -1 }, { sx: 1, sy: 0 },
                { sx: 1, sy: 1 }, { sx: 0, sy: 1 }, { sx: -1, sy: 1 }, { sx: -1, sy: 0 }]
        Item {
            id: grip
            required property var modelData
            readonly property bool corner: modelData.sx !== 0 && modelData.sy !== 0
            z: 19
            // zona para agarrar (invisible, dentro del widget para no perder el hover); el dibujo es pequeño
            width: modelData.sx === 0 ? Math.max(16, w.width - 48) : 16
            height: modelData.sy === 0 ? Math.max(16, w.height - 48) : 16
            x: modelData.sx < 0 ? 0 : modelData.sx > 0 ? w.width - width : (w.width - width) / 2
            y: modelData.sy < 0 ? 0 : modelData.sy > 0 ? w.height - height : (w.height - height) / 2
            visible: !w.pinned

            Rectangle {
                anchors.centerIn: parent
                width: grip.corner ? 8 : grip.modelData.sx === 0 ? 24 : 4
                height: grip.corner ? 8 : grip.modelData.sy === 0 ? 4 : 24
                radius: Math.min(width, height) / 2
                color: gripArea.containsMouse || gripArea.pressed ? Theme.primary : Theme.alpha(Theme.fg, 0.55)
                border.width: 1
                border.color: Theme.alpha(Theme.surface, 0.5)
                opacity: w.showHandles ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
            }
            MouseArea {
                id: gripArea
                anchors.fill: parent
                hoverEnabled: true
                preventStealing: true
                enabled: !w.pinned
                cursorShape: grip.corner ? (grip.modelData.sx === grip.modelData.sy ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor)
                           : grip.modelData.sx !== 0 ? Qt.SizeHorCursor : Qt.SizeVerCursor
                onContainsMouseChanged: w.handlesHovered += containsMouse ? 1 : -1
                property point start
                property real startX
                property real startY
                property real startW
                property real startH
                onPressed: (m) => {
                    start = mapToItem(w.area, m.x, m.y);
                    startX = w.x; startY = w.y; startW = w.width; startH = w.height;
                    w.liveZoom = w.zoom;
                    w.resizing = true;
                }
                onPositionChanged: (m) => {
                    if (!pressed) return;
                    const p = mapToItem(w.area, m.x, m.y);
                    const sx = grip.modelData.sx, sy = grip.modelData.sy;
                    const zs = [];
                    if (sx !== 0) zs.push((startW + sx * (p.x - start.x)) / w.baseW);
                    if (sy !== 0) zs.push((startH + sy * (p.y - start.y)) / w.baseH);
                    let z = zs.reduce((a, b) => a + b, 0) / zs.length;
                    // que no se salga de la pantalla
                    z = Math.min(z, (sx < 0 ? startX + startW : w.area.width - startX) / w.baseW,
                                    (sy < 0 ? startY + startH : w.area.height - startY) / w.baseH);
                    z = Math.max(w.minZoom, Math.min(w.maxZoom, z));
                    w.liveZoom = z;
                    const nw = Math.round(w.baseW * z), nh = Math.round(w.baseH * z);
                    w.x = sx < 0 ? startX + startW - nw : startX;
                    w.y = sy < 0 ? startY + startH - nh : startY;
                }
                onReleased: { w.resizing = false; w.saveZoom(); }
                onCanceled: { w.resizing = false; w.saveZoom(); }
            }
        }
    }

    // El contenido se dibuja a su tamaño base y escala con el zoom (texto e íconos incluidos).
    Item {
        id: body
        width: w.baseW
        height: w.baseH
        scale: w.zoom
        transformOrigin: Item.TopLeft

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
                            color: w.clockAccent
                            font.family: w.clockFont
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
                                font.family: w.clockFont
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
                font.family: w.clockFont
                font.pixelSize: Math.round(84 * w.clockScale); font.weight: Font.Light
                color: (w.data_.color ?? "accent") === "white" ? "white" : Qt.lighter(w.wAccent, 1.25); elide: Text.ElideRight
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
            Icon { text: Weather.ready ? Weather.icon : "cloud_off"; size: 56; fill: 1; color: w.wAccent }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                Txt { Layout.fillWidth: true; text: Weather.ready ? w.temp(Weather.temp) + w.deg : "--"; font.pixelSize: 40; font.weight: Font.Bold; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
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
                    text: "Máx " + w.temp(Weather.high) + w.deg + "  ·  Mín " + w.temp(Weather.low) + w.deg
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
                Icon { text: "sticky_note_2"; size: 20; fill: 1; color: w.wAccent }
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
                            color: modelData.v > 0.85 ? Theme.error : w.wAccent
                            Behavior on width { NumberAnimation { duration: 400 } }
                        }
                    }
                }
            }
        }

        // ------------------------------------------------------------ batería y Bluetooth
        // La batería del portátil (UPower) y la de los periféricos conectados por Bluetooth que la informan.
        ColumnLayout {
            id: batteryCol
            visible: w.type === "battery"
            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
            anchors.margins: 16
            spacing: 8
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Icon { text: "battery_charging_full"; size: 20; fill: 1; color: w.wAccent }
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
                            color: modelData.v < 0.2 ? Theme.error : w.wAccent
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
        // solo se crea en el widget de calendario (son 42 días: no se cargan en los demás widgets)
        Loader {
            id: calCol
            active: w.type === "calendar"
            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
            anchors.margins: 16
            sourceComponent: MonthCalendar {}
        }

        // ------------------------------------------------------------ música (MPRIS)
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

        // ------------------------------------------------------------ Ranita viva (mascota de escritorio)
        // La misma ranita del botón de inicio, sentada en su nenúfar. La charca respira despacito y la
        // ranita da un saltito de saludo al pasar el mouse. Usa el SVG real (inicio.svg), teñido con el
        // acento del widget. Las animaciones solo corren con el widget visible y con animaciones puestas,
        // así respeta el ciclo de vida (no rebota al recrearse) y no gasta en reposo.
        // Nota: el parpadeo/guiño con fotogramas (art/src/ranita/maqueta) queda pendiente de esos assets;
        // mientras tanto, el saludo al hover y la respiración dan vida con coste cero fuera de pantalla.
        Item {
            id: mascot
            visible: w.type === "mascota"
            anchors.fill: parent

            Rectangle {
                id: pad
                anchors.centerIn: parent
                width: Math.min(parent.width, parent.height) - 34
                height: width
                radius: width / 2
                color: Theme.alpha(w.wAccent, 0.16)
                border.width: 2
                border.color: Theme.alpha(w.wAccent, 0.45)
                SequentialAnimation on scale {
                    running: mascot.visible && Theme.animMult > 0
                    loops: Animation.Infinite
                    NumberAnimation { from: 1.0; to: 1.045; duration: 1900; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 1.045; to: 1.0; duration: 1900; easing.type: Easing.InOutSine }
                }
            }

            Image {
                id: frog
                anchors.horizontalCenter: pad.horizontalCenter
                width: Math.round(pad.width * 0.56)
                height: width
                y: pad.y + Math.round((pad.height - height) / 2) - hop
                source: Quickshell.shellDir + "/assets/inicio.svg"
                sourceSize: Qt.size(96, 96)
                smooth: true
                layer.enabled: true
                layer.effect: MultiEffect { colorization: 1.0; colorizationColor: w.wAccent }

                // salto de saludo al pasar el mouse: brinca y aterriza con un rebote (como un guiño alegre)
                property real hop: 0
                transform: Scale {
                    origin.x: frog.width / 2; origin.y: frog.height
                    yScale: 1 - frog.hop / 320          // se estira al subir, se achata al caer
                    xScale: 1 + frog.hop / 520
                }
                states: State {
                    when: mascotArea.containsMouse && Theme.animMult > 0
                    PropertyChanges { target: frog; hop: Math.round(frog.height * 0.22) }
                }
                transitions: Transition {
                    NumberAnimation { property: "hop"; duration: 460; easing.type: Easing.OutBack; easing.overshoot: 2.4 }
                }
            }

            MouseArea {
                id: mascotArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                // tocarla abre el Menú Inicio, como su hermana de la barra
                onClicked: Shell.launcherOpen = true
            }
        }
    }
}
