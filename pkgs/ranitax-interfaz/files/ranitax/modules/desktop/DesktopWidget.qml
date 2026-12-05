import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// Un widget del escritorio: reloj, clima, notas o uso del PC. Se arrastra para moverlo (la posición se guarda como
// fracción de la pantalla) y con clic derecho se quita. Viven en Settings.appearance.desktopWidgets.
// Idea tomada de Quantum Linux 2.0 (GPL-3.0-or-later, ver CREDITOS.md).
Rectangle {
    id: w
    required property var data_           // {id, type, x, y, text}
    required property Item area
    signal menu(var data, real x, real y)

    readonly property string type: data_.type
    readonly property bool clock: type === "clock"
    width: clock ? 320 : type === "notes" ? 260 : type === "sysmon" ? 272 : 292
    height: clock ? 152 : type === "notes" ? 220 : type === "sysmon" ? 152 : 128
    x: Math.round((data_.x ?? 0.7) * Math.max(1, area.width - width))
    y: Math.round((data_.y ?? 0.1) * Math.max(1, area.height - height))
    radius: Theme.radius + 4
    // el reloj va sin fondo (solo la hora grande sobre el fondo de pantalla)
    color: clock ? "transparent" : Theme.alpha(Theme.panelBase, Theme.glassOpacity("panels"))
    border.width: clock ? 0 : 1
    border.color: Theme.alpha(Theme.fg, 0.08)

    function save(fields: var): void {
        const list = (Settings.appearance.desktopWidgets ?? []).map(o => o.id === w.data_.id ? Object.assign({}, o, fields) : o);
        Settings.set("appearance", "desktopWidgets", list);
    }

    // mover
    DragHandler {
        id: drag
        target: w
        enabled: w.type !== "notes" || !note.activeFocus
        xAxis.minimum: 0; xAxis.maximum: w.area.width - w.width
        yAxis.minimum: 0; yAxis.maximum: w.area.height - w.height
        onActiveChanged: if (!active) w.save({ x: w.x / Math.max(1, w.area.width - w.width), y: w.y / Math.max(1, w.area.height - w.height) })
    }
    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: (p) => w.menu(w.data_, w.x + p.position.x, w.y + p.position.y)
    }
    HoverHandler { cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.ArrowCursor }

    // ------------------------------------------------------------ reloj
    ColumnLayout {
        visible: w.clock
        anchors.centerIn: parent
        width: parent.width
        spacing: 0
        Txt {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            text: Qt.formatTime(clockTimer.now, Settings.clock.format24h ? "HH:mm" : "h:mm AP")
            font.pixelSize: 84; font.weight: Font.Light
            color: "white"; elide: Text.ElideRight
            style: Text.Raised; styleColor: Qt.rgba(0, 0, 0, 0.25)
        }
        Txt {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            text: Qt.locale("es_CL").toString(clockTimer.now, "dddd d 'de' MMMM")
            font.pixelSize: 20; font.weight: Font.Medium
            color: Qt.rgba(1, 1, 1, 0.85); elide: Text.ElideRight
            style: Text.Raised; styleColor: Qt.rgba(0, 0, 0, 0.25)
        }
    }
    Timer {
        id: clockTimer
        property date now: new Date()
        interval: 15000; running: w.clock; repeat: true; triggeredOnStart: true
        onTriggered: now = new Date()
    }

    // ------------------------------------------------------------ clima
    Component.onCompleted: if (w.type === "weather") Weather.refresh()
    Timer { interval: 30 * 60 * 1000; repeat: true; running: w.type === "weather"; onTriggered: Weather.refresh() }
    RowLayout {
        visible: w.type === "weather"
        anchors.fill: parent; anchors.margins: 20
        spacing: 16
        Icon { text: Weather.ready ? Weather.icon : "cloud_off"; size: 56; fill: 1; color: Theme.primary }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4
            Txt { Layout.fillWidth: true; text: Weather.ready ? Math.round(Weather.temp) + "°" : "--"; font.pixelSize: 40; font.weight: Font.Bold; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
            Txt { Layout.fillWidth: true; text: Weather.ready ? Weather.text : "Sin datos del clima"; color: Theme.fgMuted; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
            Txt {
                Layout.fillWidth: true
                visible: Weather.ready
                text: "Máx " + Math.round(Weather.high) + "°  ·  Mín " + Math.round(Weather.low) + "°"
                color: Theme.fgMuted; font.pixelSize: Theme.textSmall; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
            }
        }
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
}
