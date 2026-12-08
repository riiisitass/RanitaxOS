import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.UPower
import qs.services
import qs.components

// Modo consola: biblioteca de juegos a pantalla completa, pensada para el mando (también teclado y mouse).
// Es una capa encima de Hyprland: no cierra ni mueve ventanas, así al salir el escritorio queda igual.
// Mando: cruceta o stick mueven · A juega · B sale · Y cambia el perfil de energía · LB/RB cambian la fuente ·
// botón central oculta la capa (para volver al juego) · Start vuelve a leer la biblioteca.
// Teclado: flechas, Enter, Esc, Tab / Mayús+Tab y F5.
LazyLoader {
    active: Shell.consoleOpen

    PanelWindow {
        id: win

        screen: Wm.screen
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "ranitax-consola"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"

        property int sourceIndex: 0
        readonly property string source: Games.activeSources[Math.min(sourceIndex, Games.activeSources.length - 1)]?.id ?? "all"
        readonly property var list: Games.filtered(source)
        readonly property var current: list[grid.currentIndex] ?? null
        readonly property var profiles: [PowerProfile.PowerSaver, PowerProfile.Balanced, PowerProfile.Performance]
        readonly property var profileNames: ["Ahorro", "Equilibrado", "Rendimiento"]
        readonly property int profileIndex: profiles.indexOf(PowerProfiles.profile)
        property real shown: 0

        Component.onCompleted: {
            Games.refresh();
            SysInfo.users++;
            shown = 1;
            grid.forceActiveFocus();
        }
        Component.onDestruction: SysInfo.users--
        Behavior on shown { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }

        function move(dx: int, dy: int): void {
            if (grid.count === 0) return;
            const cols = Math.max(1, Math.floor(grid.width / grid.cellWidth));
            const i = grid.currentIndex + dx + dy * cols;
            grid.currentIndex = Math.max(0, Math.min(grid.count - 1, i));
        }
        function cycleSource(step: int): void {
            const n = Games.activeSources.length;
            if (n < 2) return;
            sourceIndex = (sourceIndex + step + n) % n;
            grid.currentIndex = 0;
            Sounds.play("click");
        }
        function cycleProfile(): void {
            let i = (profileIndex + 1) % profiles.length;
            if (i === 2 && !PowerProfiles.hasPerformanceProfile) i = 0;
            PowerProfiles.profile = profiles[i];
        }
        function play(): void {
            if (!current) return;
            Games.launch(current);
            Shell.hideConsole();
        }

        Connections {
            target: Games
            function onAction(name) {
                switch (name) {
                case "arriba": win.move(0, -1); break;
                case "abajo": win.move(0, 1); break;
                case "izquierda": win.move(-1, 0); break;
                case "derecha": win.move(1, 0); break;
                case "a": win.play(); break;
                case "b": Shell.exitConsole(); break;
                case "y": win.cycleProfile(); break;
                case "lb": win.cycleSource(-1); break;
                case "rb": win.cycleSource(1); break;
                case "start": Games.refresh(); break;
                }
            }
        }

        // fondo: superficie del tema con un resplandor del acento arriba (sin desenfoque: coste mínimo)
        Rectangle {
            anchors.fill: parent
            opacity: win.shown
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.tint(Theme.surface, Theme.alpha(Theme.primary, 0.14)) }
                GradientStop { position: 0.45; color: Theme.surface }
                GradientStop { position: 1; color: Qt.darker(Theme.surface, 1.25) }
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 48
            anchors.topMargin: 36
            spacing: 24
            opacity: win.shown
            scale: 0.98 + 0.02 * win.shown

            // ------------------------------------------------ encabezado
            RowLayout {
                Layout.fillWidth: true
                spacing: 16
                Image {
                    Layout.preferredWidth: 40; Layout.preferredHeight: 40
                    source: Theme.mark
                    sourceSize: Qt.size(80, 80)
                    fillMode: Image.PreserveAspectFit
                }
                Txt {
                    Layout.maximumWidth: 260
                    text: "Modo consola"
                    font.pixelSize: Theme.textTitle + 4
                    font.weight: Font.Black
                    elide: Text.ElideRight
                }
                // fuentes (LB / RB)
                Row {
                    Layout.leftMargin: 16
                    spacing: 8
                    Repeater {
                        model: Games.activeSources
                        Rectangle {
                            id: chip
                            required property var modelData
                            required property int index
                            readonly property bool on: chip.modelData.id === win.source
                            width: chipTxt.implicitWidth + 32
                            height: 40
                            radius: 20
                            color: on ? Theme.primary : chipArea.containsMouse ? Theme.surfaceHigh : Theme.alpha(Theme.fg, 0.06)
                            Behavior on color { ColorAnimation { duration: Theme.animFast } }
                            Txt {
                                id: chipTxt
                                anchors.centerIn: parent
                                text: chip.modelData.t
                                font.weight: Font.DemiBold
                                color: chip.on ? Theme.primaryFg : Theme.fg
                            }
                            MouseArea {
                                id: chipArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { win.sourceIndex = chip.index; grid.currentIndex = 0; }
                            }
                        }
                    }
                }
                Item { Layout.fillWidth: true }

                // rendimiento: procesador, memoria, temperatura y batería
                component Stat: RowLayout {
                    property string icon: ""
                    property string value: ""
                    property color tint: Theme.fg
                    spacing: 6
                    Icon { text: parent.icon; size: 20; color: parent.tint }
                    Txt {
                        Layout.maximumWidth: 90
                        text: parent.value
                        font.weight: Font.DemiBold
                        font.features: ({ "tnum": 1 })
                        elide: Text.ElideRight
                    }
                }
                Stat { icon: "memory"; value: Math.round(SysInfo.cpu * 100) + " %" }
                Stat { icon: "memory_alt"; value: Math.round(SysInfo.ram * 100) + " %" }
                Stat {
                    visible: SysInfo.temp > 0
                    icon: "device_thermostat"
                    value: Math.round(SysInfo.temp) + " °C"
                    tint: SysInfo.temp >= 85 ? Theme.error : SysInfo.temp >= 70 ? Theme.tertiary : Theme.fg
                }
                Stat {
                    visible: UPower.displayDevice?.isLaptopBattery ?? false
                    icon: UPower.onBattery ? "battery_5_bar" : "battery_charging_full"
                    value: Math.round((UPower.displayDevice?.percentage ?? 0) * 100) + " %"
                }
                // perfil de energía (Y)
                Rectangle {
                    visible: win.profileIndex >= 0
                    implicitWidth: profRow.implicitWidth + 28
                    implicitHeight: 40
                    radius: 20
                    color: profArea.containsMouse ? Theme.surfaceHigh : Theme.alpha(Theme.fg, 0.06)
                    RowLayout {
                        id: profRow
                        anchors.centerIn: parent
                        spacing: 8
                        Icon { text: ["eco", "balance", "bolt"][Math.max(0, win.profileIndex)]; size: 18; fill: 1; color: Theme.primary }
                        Txt { text: win.profileNames[Math.max(0, win.profileIndex)]; font.weight: Font.DemiBold }
                    }
                    MouseArea { id: profArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.cycleProfile() }
                }
                Txt {
                    text: Qt.formatTime(clock.date, Settings.clock.format24h ? "HH:mm" : "h:mm AP")
                    font.pixelSize: Theme.textLarge + 2
                    font.weight: Font.Bold
                    font.features: ({ "tnum": 1 })
                }
            }

            // ----------------------------------------------------- grilla
            GridView {
                id: grid
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: win.list
                cellWidth: 220
                cellHeight: 360
                focus: true
                keyNavigationEnabled: true
                highlightFollowsCurrentItem: true
                preferredHighlightBegin: height * 0.2
                preferredHighlightEnd: height * 0.8
                highlightRangeMode: GridView.ApplyRange
                highlightMoveDuration: Theme.anim
                boundsBehavior: Flickable.StopAtBounds
                Keys.onReturnPressed: win.play()
                Keys.onEnterPressed: win.play()
                Keys.onEscapePressed: Shell.exitConsole()
                Keys.onTabPressed: win.cycleSource(1)
                Keys.onBacktabPressed: win.cycleSource(-1)
                Keys.onPressed: e => { if (e.key === Qt.Key_F5) { Games.refresh(); e.accepted = true; } }

                delegate: Item {
                    id: tile
                    required property var modelData
                    required property int index
                    readonly property bool focused: GridView.isCurrentItem
                    width: grid.cellWidth
                    height: grid.cellHeight

                    Rectangle {
                        id: cover
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 12
                        width: 188
                        height: 282
                        radius: Theme.radiusLarge
                        color: Theme.surfaceHigh
                        border.width: tile.focused ? 3 : 0
                        border.color: Theme.primary
                        clip: true
                        scale: tile.focused ? 1.07 : 1
                        z: tile.focused ? 1 : 0
                        Behavior on scale {
                            NumberAnimation { duration: Theme.anim; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.springBezier }
                        }

                        readonly property bool iconArt: tile.modelData.art.startsWith("icon:")
                        Image {
                            id: art
                            anchors.fill: parent
                            anchors.margins: cover.border.width
                            visible: !cover.iconArt && status === Image.Ready
                            source: !cover.iconArt && tile.modelData.art ? "file://" + tile.modelData.art : ""
                            sourceSize: Qt.size(376, 564)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                        // sin portada: el ícono de la app o la inicial sobre el acento
                        ColumnLayout {
                            anchors.centerIn: parent
                            visible: !art.visible
                            spacing: 12
                            AppIcon {
                                visible: cover.iconArt
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: 96; Layout.preferredHeight: 96
                                size: 96
                                name: tile.modelData.art.slice(5)
                            }
                            Txt {
                                visible: !cover.iconArt
                                Layout.alignment: Qt.AlignHCenter
                                text: tile.modelData.name.charAt(0).toUpperCase()
                                font.pixelSize: 72
                                font.weight: Font.Black
                                color: Theme.primary
                            }
                        }
                        // fuente del juego
                        Rectangle {
                            anchors.left: parent.left; anchors.bottom: parent.bottom
                            anchors.margins: 10
                            implicitWidth: srcTxt.implicitWidth + 16
                            implicitHeight: 24
                            radius: 12
                            color: Theme.alpha(Theme.scrim, 0.6)
                            Txt {
                                id: srcTxt
                                anchors.centerIn: parent
                                text: Games.sourceName(tile.modelData.source)
                                font.pixelSize: Theme.textSmall
                                font.weight: Font.DemiBold
                                color: Theme.primaryContainerFg
                            }
                        }
                    }
                    Txt {
                        anchors.top: cover.bottom
                        anchors.topMargin: 16
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: cover.width
                        horizontalAlignment: Text.AlignHCenter
                        text: tile.modelData.name
                        font.weight: tile.focused ? Font.Bold : Font.Medium
                        color: tile.focused ? Theme.fg : Theme.fgMuted
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }
                    MouseArea {
                        anchors.fill: cover
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { if (grid.currentIndex === tile.index) win.play(); else grid.currentIndex = tile.index; }
                    }
                }

                // biblioteca vacía o leyendo
                ColumnLayout {
                    anchors.centerIn: parent
                    visible: grid.count === 0
                    spacing: 16
                    width: Math.min(parent.width, 520)
                    Icon {
                        Layout.alignment: Qt.AlignHCenter
                        text: Games.loading ? "hourglass_top" : "sports_esports"
                        size: 64
                        color: Theme.primary
                    }
                    Txt {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: Games.loading ? "Buscando tus juegos…" : "No encontramos juegos instalados"
                        font.pixelSize: Theme.textTitle
                        font.weight: Font.Bold
                        elide: Text.ElideRight
                    }
                    Txt {
                        Layout.fillWidth: true
                        visible: !Games.loading
                        horizontalAlignment: Text.AlignHCenter
                        text: "Instala juegos desde Steam, Lutris, Heroic o la Tienda de RanitaxOS y aparecerán aquí."
                        color: Theme.fgMuted
                        wrapMode: Text.WordWrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                    }
                    PillButton {
                        Layout.alignment: Qt.AlignHCenter
                        visible: !Games.loading
                        icon: "storefront"
                        text: "Abrir la Tienda"
                        onClicked: { Shell.exitConsole(); Shell.store(); }
                    }
                }
            }

            // ------------------------------------------- ayuda de botones
            RowLayout {
                Layout.fillWidth: true
                spacing: 24
                component Hint: RowLayout {
                    property string key: ""
                    property string label: ""
                    spacing: 8
                    Rectangle {
                        implicitWidth: Math.max(32, keyTxt.implicitWidth + 16)
                        implicitHeight: 32
                        radius: 16
                        color: Theme.alpha(Theme.fg, 0.10)
                        border.width: 1
                        border.color: Theme.alpha(Theme.fg, 0.18)
                        Txt {
                            id: keyTxt
                            anchors.centerIn: parent
                            text: parent.parent.key
                            font.pixelSize: Theme.textSmall
                            font.weight: Font.Bold
                        }
                    }
                    Txt { text: parent.label; color: Theme.fgMuted; font.weight: Font.Medium }
                }
                Hint { key: "A"; label: "Jugar" }
                Hint { key: "B"; label: "Salir" }
                Hint { key: "Y"; label: "Energía" }
                Hint { key: "LB  RB"; label: "Fuente" }
                Hint { key: "Start"; label: "Actualizar" }
                Item { Layout.fillWidth: true }
                RowLayout {
                    spacing: 8
                    Icon {
                        text: Games.controllers > 0 ? "sports_esports" : "keyboard"
                        size: 20
                        color: Games.controllers > 0 ? Theme.primary : Theme.fgMuted
                    }
                    Txt {
                        Layout.maximumWidth: 360
                        text: Games.evdevMissing ? "Sin lector de mando (falta python-evdev): usa el teclado"
                            : Games.controllers > 0 ? (Games.controllers === 1 ? "Mando conectado" : Games.controllers + " mandos conectados")
                            : "Conecta un mando o usa el teclado"
                        color: Theme.fgMuted
                        elide: Text.ElideRight
                    }
                }
                PillButton {
                    icon: "logout"
                    text: "Salir"
                    onClicked: Shell.exitConsole()
                }
            }
        }

        SystemClock { id: clock; precision: SystemClock.Minutes }
    }
}
