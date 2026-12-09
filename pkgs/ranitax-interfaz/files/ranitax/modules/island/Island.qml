import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Mpris
import qs.services
import qs.components

// Isla dinámica (Caelestial): una píldora arriba al centro que cambia de forma según lo que pasa.
// Prioridad: volumen o brillo > modo juego > notificaciones > la música que suena.
// Con la música, al pasar el mouse se agranda con el título y los controles.
Scope {
    id: island
    // para videos: qs -c ranitax ipc call island demo volume 0.6 (no toca el volumen real)
    property real demoLevel: -1
    signal demoFlash(string kind)
    // Colores de la carátula: los 3 más vivos, un poco más brillantes para que luzcan
    readonly property var player: Media.player
    ColorQuantizer {
        id: quant
        source: island.player ? Media.artUrl : ""
        depth: 3
        rescaleSize: 64
    }
    readonly property var picked: {
        const cs = (quant.colors ?? []).slice();
        if (!island.player || !cs.length) return [];
        cs.sort((a, b) => (b.hsvSaturation * b.hsvValue) - (a.hsvSaturation * a.hsvValue));
        return cs.slice(0, 3).map(c => Qt.hsva(c.hsvHue < 0 ? 0.75 : c.hsvHue, Math.min(1, Math.max(0.45, c.hsvSaturation * 1.2)),
                                               Math.min(1, Math.max(0.75, c.hsvValue * 1.25)), 1));
    }
    onPickedChanged: Shell.musicColors = picked

    IpcHandler {
        target: "island"
        function demo(kind: string, level: real): void { island.demoLevel = level; island.demoFlash(kind); }
    }

Variants {
    model: Quickshell.screens

    PanelWindow {
        id: win
        required property ShellScreen modelData
        screen: modelData

        readonly property bool enabled_: !Serp.on && Settings.layout.topBar.island && Shell.showChromeOn(modelData)
        // con el panel de rendimiento/clima/widgets abierto, la música se aparta (el panel trae su propia tarjeta):
        // así nunca se pisan los dos
        readonly property bool yieldToDashboard: Shell.dashboardOpen && !!player && flash === "" && !notif
        readonly property bool yieldToDesktopClock: mode === "idle" && Shell.desktopClockVisibleOn(modelData)
        // el widget «Música» del escritorio ya está a la vista: la isla no repite el reproductor
        readonly property bool yieldToDesktopMedia: Shell.desktopMediaVisibleOn(modelData)
        visible: enabled_ && !(Wm.active?.fullscreen ?? false) && !yieldToDashboard
        // sobre la barra de arriba (si no, la barra se queda con el mouse)
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "ranitax-island"
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true }
        // con la barra de tareas arriba, la isla va justo debajo de ella
        readonly property bool dockTop: !Serp.on && Settings.dock.position === "top"
        readonly property bool dockAttached: Settings.dock.shape === "attached" || (Settings.dock.shape === "auto" && !Settings.dock.floating && !Atomic.on)
        margins.top: dockTop ? Math.round(56 * Theme.dockScale) + (dockAttached ? 0 : 10) + 8
                   : Settings.layout.style === "single" ? 8 : (Settings.layout.topBar.floating ? 9 : 5)
        implicitWidth: Math.min(640, (modelData?.width ?? 640))
        implicitHeight: 190
        color: "transparent"
        // solo la píldora recibe el mouse (lo transparente deja pasar los clics)
        mask: Region { item: pill }

        // ------------------------------------------------------------ estado
        // el que suena; si se pausó con el mouse encima, sigue a la vista para poder darle play de nuevo
        readonly property var playing: Media.player
        property var lastPlayer: null
        onPlayingChanged: if (playing) lastPlayer = playing
        readonly property var player: playing
            ?? (hovered && lastPlayer && Mpris.players.values.indexOf(lastPlayer) >= 0 ? lastPlayer : null)
        // datos de la pista ya estabilizados (services/Media) para el que suena; el pausado bajo el mouse, tal cual
        readonly property string tTitle: player && player === Media.player ? Media.title : (player?.trackTitle ?? "")
        readonly property string tArtist: player && player === Media.player ? Media.artist : (player?.trackArtist ?? "")
        readonly property string tArt: player && player === Media.player ? Media.artUrl : (player?.trackArtUrl ?? "")
        property string flash: ""                  // volume | brightness | game
        property bool hovered: false
        Timer { id: flashTimer; interval: 1800; onTriggered: win.flash = "" }
        function show(k: string): void { flash = k; flashTimer.restart(); }
        Connections { target: Audio; function onChanged() { if (win.enabled_) win.show("volume"); } }
        Connections { target: Brightness; function onChanged() { if (win.enabled_) win.show("brightness"); } }
        Connections { target: Shell; function onGameModeChanged() { if (win.enabled_) win.show("game"); } }
        Connections { target: island; function onDemoFlash(kind) { win.show(kind); } }
        readonly property real level: island.demoLevel >= 0 ? island.demoLevel
            : mode === "brightness" ? Brightness.value : (Audio.muted ? 0 : Audio.volume)

        // la notificación que se muestra (la más nueva); se va sola a los 5 s o al tocarla
        readonly property var notif: enabled_ && !Shell.controlCenterOpen ? (Notifs.popups[0] ?? null) : null
        Timer {
            running: !!win.notif && !win.hovered
            interval: 5000
            onTriggered: if (win.notif) Notifs.dismissPopup(win.notif)
        }

        // en reposo la isla es el reloj: la barra de arriba deja solo la fecha (sin dos relojes a la vez)
        property string lastScreen: ""
        readonly property string screenName: modelData?.name ?? ""
        readonly property bool showsClock: visible && mode === "idle" && !yieldToDesktopClock && !tucked
        // la barra de arriba se escondió por una ventana maximizada: la isla sube con ella (los avisos, el volumen
        // y el brillo igual bajan a mostrarse)
        readonly property bool tucked: !!Shell.topHidden[screenName] && (mode === "idle" || mode === "music")
        onScreenNameChanged: {
            if (lastScreen && lastScreen !== screenName) Shell.setIslandClock(lastScreen, false);
            lastScreen = screenName;
            if (screenName) Shell.setIslandClock(screenName, showsClock);
        }
        onShowsClockChanged: Shell.setIslandClock(screenName, showsClock)
        Component.onCompleted: { lastScreen = screenName; Shell.setIslandClock(screenName, showsClock); }
        Component.onDestruction: Shell.setIslandClock(lastScreen, false)

        readonly property string mode: flash !== "" ? flash
            : notif ? "notif"
            : player && !yieldToDesktopMedia ? (hovered && !Shell.dashboardOpen ? "musicBig" : "music")
            : "idle"
        // tamaño de cada forma
        readonly property size target: ({
            // con un reloj grande en el escritorio la isla queda como una «manilla» discreta (estilo iPhone):
            // al pasar el mouse crece y dice qué abre
            idle: yieldToDesktopClock ? (hovered ? Qt.size(164, 34) : Qt.size(76, 18))
                                      : Qt.size(Math.max(118, idleRow.implicitWidth + 32), 36),
            music: Qt.size(288, 40), musicBig: Qt.size(468, 152),
            volume: Qt.size(320, 46), brightness: Qt.size(320, 46), game: Qt.size(300, 46),
            notif: Qt.size(440, (notif?.actions ?? []).filter(a => a.identifier !== "default").length ? 118 : 78)
        })[mode] ?? Qt.size(118, 34)

        // ------------------------------------------------ cómo se deforma
        // El tamaño sigue a un resorte; la velocidad del cambio aplasta la píldora (se estira a lo
        // ancho y se afina de alto, y rebota), como una gota de gelatina.
        property real lastW: pill.width
        property real lastH: pill.height
        property real squash: 0                 // + se estira a lo ancho, - a lo alto
        property real energy: 0                 // 0..1: qué tan fuerte se está transformando
        // Solo corre mientras la píldora cambia de forma; al quedar quieta se detiene (así no
        // se redibuja la pantalla 60 veces por segundo sin motivo).
        property bool morphing: false
        Connections {
            target: pill
            function onWidthChanged() { win.morphing = true; }
            function onHeightChanged() { win.morphing = true; }
        }
        FrameAnimation {
            running: win.visible && win.morphing
            onTriggered: {
                const dt = Math.max(0.008, frameTime);
                const vw = (pill.width - win.lastW) / dt, vh = (pill.height - win.lastH) / dt;
                win.lastW = pill.width; win.lastH = pill.height;
                const target = Math.max(-0.16, Math.min(0.16, (vw - vh * 1.6) / 3200));
                win.squash += (target - win.squash) * Math.min(1, dt * 14);
                const e = Math.min(1, (Math.abs(vw) + Math.abs(vh)) / 1400);
                win.energy = Math.max(e, win.energy - dt * 1.6);
                if (Math.abs(vw) < 2 && Math.abs(vh) < 2 && win.energy < 0.01 && Math.abs(win.squash) < 0.002) {
                    win.energy = 0; win.squash = 0; win.morphing = false;
                }
            }
        }
        readonly property bool rich: mode === "musicBig" || mode === "game"

        // resplandor con el acento del estilo detrás de la píldora
        Item {
            id: glowSrc
            anchors.centerIn: pill
            width: pill.width + 10; height: pill.height + 10
            visible: false
            layer.enabled: glowWrap.visible
            Rectangle {
                anchors.fill: parent
                radius: Math.min(height / 2, 34)
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Shell.tint(0, Theme.brandCyan); Behavior on color { ColorAnimation { duration: 900 } } }
                    GradientStop { position: 0.5; color: Shell.tint(1, Theme.brandIndigo); Behavior on color { ColorAnimation { duration: 900 } } }
                    GradientStop { position: 1; color: Shell.tint(2, Theme.brandViolet); Behavior on color { ColorAnimation { duration: 900 } } }
                }
            }
        }
        // opacidad animada fuera de MultiEffect para no recalcular blur por CPU en cada cuadro
        Item {
            id: glowWrap
            anchors.fill: glowSrc
            visible: opacity > 0.01
            transform: Scale { origin.x: glowSrc.width / 2; origin.y: 0; xScale: 1 + win.squash * 0.35; yScale: 1 - win.squash }
            opacity: Math.min(0.9, (win.rich ? 0.42 : win.mode === "idle" ? 0 : win.mode === "music" ? 0.26 : 0.16) + win.energy * 0.75)
            Behavior on opacity { NumberAnimation { duration: 260 } }
            MultiEffect {
                anchors.fill: parent
                source: glowSrc
                blurEnabled: true
                blurMax: 48
                blur: 1
            }
        }

        Rectangle {
            id: pill
            anchors.horizontalCenter: parent.horizontalCenter
            y: win.tucked ? -height - 16 : 0
            Behavior on y { NumberAnimation { duration: Theme.animSlow; easing.type: Easing.OutCubic } }
            width: win.target.width
            height: win.target.height
            radius: Math.min(height / 2, Theme.corners === "sharp" ? 14 : 30)
            // la isla siempre es oscura (texto claro encima): en el modo claro se usa el color del texto
            // como fondo; antes era Theme.surface y en modo claro el texto blanco no se leía
            color: Atomic.on ? "transparent" : (Theme.dark ? Theme.surface : Theme.fg)
            // Atomic: la isla es de Cristal Cuántico y brilla más mientras se transforma
            Loader {
                anchors.fill: parent
                active: Atomic.on
                sourceComponent: Glass { radius: pill.radius; dim: 0.6; glow: win.energy * 0.8; lightGlass: false }
            }
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.08 + 0.25 * win.energy)
            clip: true
            antialiasing: true
            Behavior on width { SpringAnimation { spring: 3.4; damping: 0.24; epsilon: 0.25 } }
            Behavior on height { SpringAnimation { spring: 3.8; damping: 0.28; epsilon: 0.25 } }
            transform: Scale {
                origin.x: pill.width / 2
                origin.y: 0
                xScale: 1 + win.squash * 0.35
                yScale: 1 - win.squash
            }
            // brillo superior con el acento del estilo que se enciende al transformarse
            Rectangle {
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width - 2 * Math.min(parent.radius, 24)
                height: 1.5
                opacity: 0.25 + 0.75 * win.energy + (win.rich ? 0.3 : 0)
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 0.3; color: Shell.tint(0, Theme.brandCyan) }
                    GradientStop { position: 0.7; color: Shell.tint(2, Theme.brandViolet) }
                    GradientStop { position: 1; color: "transparent" }
                }
            }

            // tinte de la carátula: la isla toma el color de lo que suena (suave en la pequeña, más en la grande)
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                opacity: win.mode === "musicBig" ? 1 : win.mode === "music" ? 0.6 : 0
                visible: opacity > 0.01
                Behavior on opacity { NumberAnimation { duration: Theme.animSlow } }
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Theme.alpha(Shell.tint(0, Theme.brandIndigo), 0.34) }
                    GradientStop { position: 0.55; color: Theme.alpha(Shell.tint(1, Theme.brandViolet), 0.12) }
                    GradientStop { position: 1; color: "transparent" }
                }
            }

            // debajo de los controles: detecta el mouse y abre el panel al tocarla en reposo
            MouseArea {
                anchors.fill: parent
                z: -1
                cursorShape: win.mode === "idle" ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: if (win.mode === "idle") Shell.toggleDashboard()
            }
            // HoverHandler y no el MouseArea de abajo: este sigue viendo el mouse cuando pasa sobre los botones
            // (antes la isla se achicaba al llegar a pausa y el botón «se escapaba»)
            HoverHandler { onHoveredChanged: win.hovered = hovered }

            // Cada contenido: lo anterior se va rápido y lo nuevo entra cuando la forma ya cambió,
            // subiendo un poco y con un fundido (nunca se ven dos encimados).
            component Face: Item {
                id: face
                property string when: ""
                readonly property bool on: win.mode === when
                anchors.fill: parent
                opacity: 0
                scale: 0.94
                visible: opacity > 0.01
                transform: Translate { id: lift; y: 6 }
                states: State {
                    when: face.on
                    PropertyChanges { face.opacity: 1; face.scale: 1; lift.y: 0 }
                }
                transitions: [
                    Transition {
                        to: ""
                        NumberAnimation { properties: "opacity,scale,y"; duration: 110; easing.type: Easing.InCubic }
                    },
                    Transition {
                        from: ""
                        SequentialAnimation {
                            PauseAnimation { duration: 150 }
                            ParallelAnimation {
                                NumberAnimation { property: "opacity"; duration: 260; easing.type: Easing.OutCubic }
                                NumberAnimation { property: "scale"; duration: 380; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
                                NumberAnimation { target: lift; property: "y"; duration: 380; easing.type: Easing.OutCubic }
                            }
                        }
                    }
                ]
            }

            // ------------------------------------------------------- en reposo
            Face {
                when: "idle"
                Row {
                    id: idleRow
                    anchors.centerIn: parent
                    spacing: win.yieldToDesktopClock ? 6 : 8
                    // en reposo: solo una rayita clara (la manilla); al pasar el mouse, «Abrir el panel»
                    Rectangle {
                        visible: win.yieldToDesktopClock && !win.hovered
                        anchors.verticalCenter: parent.verticalCenter
                        width: 32; height: 4; radius: 2
                        color: Qt.rgba(1, 1, 1, 0.55)
                    }
                    Icon {
                        visible: win.yieldToDesktopClock && win.hovered
                        anchors.verticalCenter: parent.verticalCenter
                        text: "widgets"
                        fill: 1
                        size: 16
                        color: "white"
                    }
                    Txt {
                        visible: win.yieldToDesktopClock && win.hovered
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Abrir el panel"
                        color: "white"; font.weight: Font.DemiBold; font.pixelSize: 12
                        verticalAlignment: Text.AlignVCenter
                    }
                    // el reloj central de la barra: la hora grande y, al lado, la fecha
                    Txt {
                        visible: !win.yieldToDesktopClock
                        anchors.verticalCenter: parent.verticalCenter
                        text: Qt.formatTime(clock.date, Settings.clock.format24h ? "HH:mm" : "h:mm AP")
                        color: "white"; font.weight: Font.Bold; font.pixelSize: Theme.textNormal + 1
                        font.features: ({ "tnum": 1 })
                        verticalAlignment: Text.AlignVCenter
                    }
                    Rectangle {
                        visible: !win.yieldToDesktopClock && Settings.clock.showDate
                        anchors.verticalCenter: parent.verticalCenter
                        width: 4; height: 4; radius: 2
                        color: Theme.primary
                    }
                    Txt {
                        visible: !win.yieldToDesktopClock && Settings.clock.showDate
                        anchors.verticalCenter: parent.verticalCenter
                        text: clock.date.toLocaleDateString(Theme.locale, "ddd d MMM")
                        color: Qt.rgba(1, 1, 1, 0.7); font.weight: Font.Medium; font.pixelSize: Theme.textSmall + 1
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }

            // --------------------------------------------- volumen y brillo
            Face {
                when: win.mode === "volume" || win.mode === "brightness" ? win.mode : "-"
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 18; anchors.rightMargin: 20
                    spacing: 12
                    Icon {
                        text: win.mode === "brightness" ? "light_mode" : Audio.icon
                        size: 20; fill: 1; color: "white"
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 6; radius: 3
                        color: Qt.rgba(1, 1, 1, 0.14)
                        Rectangle {
                            width: parent.width * win.level
                            height: parent.height; radius: 3
                            Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: Theme.brandCyan }
                                GradientStop { position: 0.5; color: Theme.brandIndigo }
                                GradientStop { position: 1; color: Theme.brandViolet }
                            }
                        }
                    }
                    Txt {
                        Layout.preferredWidth: 34
                        horizontalAlignment: Text.AlignRight
                        text: Math.round(100 * win.level)
                        color: "white"; font.weight: Font.Bold; font.pixelSize: 13
                    }
                }
            }

            // ------------------------------------------------------ notificación
            Face {
                when: "notif"
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const n = win.notif;
                        if (!n) return;
                        const def = n.actions.find(a => a.identifier === "default");
                        if (def) def.invoke();
                        Notifs.dismissPopup(n);
                    }
                }
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 8
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12
                        Rectangle {
                            Layout.preferredWidth: 46; Layout.preferredHeight: 46; radius: 14
                            color: Qt.rgba(1, 1, 1, 0.08)
                            Image {
                                id: notifImg
                                anchors.fill: parent; anchors.margins: 6
                                visible: status === Image.Ready && !Notifs.hasSymbol(win.notif)
                                source: !win.notif || Notifs.hasSymbol(win.notif) ? ""
                                        : (win.notif.appIcon ? (Quickshell.iconPath(win.notif.appIcon, true) || Apps.iconPathFor(win.notif.appIcon) || win.notif.image) : win.notif.image)
                                sourceSize: Qt.size(68, 68)
                                fillMode: Image.PreserveAspectFit
                            }
                            // sin ícono de la app (o con símbolo propio, como el ventilador): símbolo Material
                            Icon {
                                anchors.centerIn: parent
                                visible: !notifImg.visible
                                text: Notifs.symbolFor(win.notif)
                                size: 24; fill: 1
                                color: Shell.tint(0, Theme.primary)
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Txt {
                                Layout.fillWidth: true
                                text: win.notif ? (win.notif.summary || win.notif.appName) : ""
                                color: "white"; font.weight: Font.Bold; elide: Text.ElideRight
                            }
                            Txt {
                                Layout.fillWidth: true
                                visible: text !== ""
                                text: win.notif ? win.notif.body.replace(/<[^>]+>/g, "").replace(/\s+/g, " ") : ""
                                color: Qt.rgba(1, 1, 1, 0.65); font.pixelSize: 12; elide: Text.ElideRight
                            }
                        }
                        Txt { text: win.notif?.appName ?? ""; color: Qt.rgba(1, 1, 1, 0.4); font.pixelSize: 11 }
                    }
                    Row {
                        spacing: 8
                        visible: actRep.count > 0
                        Repeater {
                            id: actRep
                            model: (win.notif?.actions ?? []).filter(a => a.identifier !== "default").slice(0, 3)
                            Rectangle {
                                required property var modelData
                                width: actT.implicitWidth + 26; height: 30; radius: 15
                                color: actArea.containsMouse ? Qt.rgba(1, 1, 1, 0.2) : Qt.rgba(1, 1, 1, 0.1)
                                Txt { id: actT; anchors.centerIn: parent; text: parent.modelData.text; color: "white"; font.pixelSize: 12; font.weight: Font.DemiBold }
                                MouseArea {
                                    id: actArea
                                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: { const n = win.notif; parent.modelData.invoke(); if (n) Notifs.dismissPopup(n); }
                                }
                            }
                        }
                    }
                }
            }

            // ------------------------------------------------------ modo juego
            Face {
                when: "game"
                Row {
                    anchors.centerIn: parent
                    spacing: 10
                    Icon { anchors.verticalCenter: parent.verticalCenter; text: "sports_esports"; size: 22; fill: 1; color: Shell.gameMode ? Theme.brandCyan : "white" }
                    Txt {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Shell.gameMode ? "Modo juego activado" : "Modo juego desactivado"
                        color: "white"; font.weight: Font.Bold
                    }
                }
            }

            // ---------------------------------------------- música (pequeña)
            // carátula con las esquinas redondeadas de verdad (clip solo recorta en rectángulo)
            component Art: Item {
                id: art
                property real radius: 9
                Rectangle { anchors.fill: parent; radius: art.radius; color: Qt.rgba(1, 1, 1, 0.08) }
                Image {
                    id: artImg
                    anchors.fill: parent
                    source: win.tArt
                    sourceSize: Qt.size(art.width * 2, art.height * 2)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: false
                    layer.enabled: true
                }
                Rectangle { id: artMask; anchors.fill: parent; radius: art.radius; visible: false; layer.enabled: true; layer.smooth: true }
                MultiEffect {
                    anchors.fill: parent
                    source: artImg
                    maskEnabled: true
                    maskSource: artMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1
                }
                Icon { anchors.centerIn: parent; visible: !win.tArt; text: "music_note"; size: 16; color: "white" }
            }
            component Bars: Row {
                spacing: 3
                Repeater {
                    model: 4
                    Rectangle {
                        required property int index
                        anchors.verticalCenter: parent.verticalCenter
                        width: 3; radius: 1.5
                        color: Shell.tint(index, [Theme.brandCyan, Theme.brandIndigo, Theme.brandViolet, Theme.brandCyan][index])
                        Behavior on color { ColorAnimation { duration: 900 } }
                        // en pausa quedan bajas y quietas (antes seguían bailando sin sonido)
                        height: win.player?.isPlaying ? 6 + 10 * Math.abs(Math.sin(waves.t * (3 + index * 1.3) + index)) : 4
                        Behavior on height { enabled: !(win.player?.isPlaying ?? false); NumberAnimation { duration: Theme.anim } }
                    }
                }
            }
            QtObject { id: waves; property real t: 0 }
            FrameAnimation {
                running: win.visible && (win.player?.isPlaying ?? false) && (win.mode === "music" || win.mode === "musicBig")
                         && !Shell.gameMode && !Shell.locked
                onTriggered: waves.t += frameTime
            }
            // m:ss (o h:mm:ss) para el tiempo de la pista
            function fmtTime(sec: real): string {
                const t = Math.max(0, Math.floor(sec));
                const h = Math.floor(t / 3600), m = Math.floor((t % 3600) / 60), ss = t % 60;
                const s2 = (ss < 10 ? "0" : "") + ss;
                return h > 0 ? h + ":" + (m < 10 ? "0" : "") + m + ":" + s2 : m + ":" + s2;
            }

            Face {
                when: "music"
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 6; anchors.rightMargin: 16
                    spacing: 10
                    Art { Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 14 }
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 0
                        Txt {
                            Layout.fillWidth: true
                            text: win.tTitle || win.player?.identity || ""
                            color: "white"; font.weight: Font.DemiBold; font.pixelSize: 12
                            elide: Text.ElideRight; maximumLineCount: 1
                            verticalAlignment: Text.AlignVCenter; lineHeight: 1.0
                        }
                        Txt {
                            Layout.fillWidth: true
                            visible: text !== ""
                            text: win.tArtist
                            color: Qt.rgba(1, 1, 1, 0.62); font.pixelSize: 11
                            elide: Text.ElideRight; maximumLineCount: 1
                            verticalAlignment: Text.AlignVCenter; lineHeight: 1.0
                        }
                    }
                    Icon {
                        visible: !(win.player?.isPlaying ?? true)
                        text: "pause"; size: 16; fill: 1; color: Qt.rgba(1, 1, 1, 0.7)
                    }
                    Bars { visible: win.player?.isPlaying ?? false }
                }
                // progreso de la pista: una línea fina abajo, entre las curvas de la píldora
                Rectangle {
                    visible: Media.length > 0
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 3
                    x: 20; width: parent.width - 40; height: 2; radius: 1
                    color: Qt.rgba(1, 1, 1, 0.12)
                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, Media.length > 0 ? Media.position / Media.length : 0))
                        height: parent.height; radius: 1
                        color: Shell.tint(0, Theme.brandCyan)
                        Behavior on width { NumberAnimation { duration: Theme.anim } }
                    }
                }
            }

            // ------------------------------------------------- música (grande)
            Face {
                when: "musicBig"
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 14
                    Art { Layout.preferredWidth: 120; Layout.preferredHeight: 120; radius: 20 }
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 2
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Txt {
                                Layout.fillWidth: true
                                text: win.tTitle || "Sin título"
                                color: "white"; font.weight: Font.Bold; font.pixelSize: 16
                                elide: Text.ElideRight; maximumLineCount: 1
                                verticalAlignment: Text.AlignVCenter
                            }
                            // de dónde sale el sonido (Spotify, LibreWolf…)
                            Rectangle {
                                visible: (win.player?.identity ?? "") !== ""
                                Layout.maximumWidth: 120
                                implicitWidth: srcTxt.implicitWidth + 16; implicitHeight: 20; radius: 10
                                color: Qt.rgba(1, 1, 1, 0.1)
                                Txt {
                                    id: srcTxt
                                    anchors.centerIn: parent
                                    width: Math.min(implicitWidth, 104)
                                    text: win.player?.identity ?? ""
                                    color: Qt.rgba(1, 1, 1, 0.7); font.pixelSize: 10; font.weight: Font.DemiBold
                                    elide: Text.ElideRight; maximumLineCount: 1
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }
                        }
                        Txt {
                            Layout.fillWidth: true
                            text: win.tArtist || win.player?.identity || ""
                            color: Qt.rgba(1, 1, 1, 0.64); font.pixelSize: 12
                            elide: Text.ElideRight; maximumLineCount: 1
                            verticalAlignment: Text.AlignVCenter
                        }
                        Item { Layout.fillHeight: true }
                        // progreso con búsqueda: clic o arrastre (mientras se arrastra se ve dónde caerá)
                        RowLayout {
                            id: scrub
                            Layout.fillWidth: true
                            visible: Media.length > 0
                            spacing: 8
                            property real dragFrac: -1
                            readonly property real frac: dragFrac >= 0 ? dragFrac
                                : Math.max(0, Math.min(1, Media.length > 0 ? Media.position / Media.length : 0))
                            Txt {
                                Layout.preferredWidth: 38
                                text: pill.fmtTime(scrub.frac * Media.length)
                                color: Qt.rgba(1, 1, 1, 0.6); font.pixelSize: 11
                                font.features: ({ "tnum": 1 })
                                horizontalAlignment: Text.AlignRight
                            }
                            Item {
                                Layout.fillWidth: true
                                implicitHeight: 14
                                Rectangle {
                                    id: track
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width
                                    height: scrubArea.containsMouse || scrubArea.pressed ? 6 : 4
                                    radius: height / 2
                                    color: Qt.rgba(1, 1, 1, 0.18)
                                    Behavior on height { NumberAnimation { duration: Theme.animFast } }
                                    Rectangle {
                                        width: parent.width * scrub.frac
                                        height: parent.height
                                        radius: parent.radius
                                        gradient: Gradient {
                                            orientation: Gradient.Horizontal
                                            GradientStop { position: 0; color: Shell.tint(0, Theme.brandCyan) }
                                            GradientStop { position: 1; color: Shell.tint(2, Theme.brandViolet) }
                                        }
                                        Behavior on width { enabled: scrub.dragFrac < 0; NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
                                    }
                                }
                                // perilla: aparece al pasar el mouse o al arrastrar
                                Rectangle {
                                    visible: Media.canSeek
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: parent.width * scrub.frac - width / 2
                                    width: 12; height: 12; radius: 6
                                    color: "white"
                                    scale: scrubArea.containsMouse || scrubArea.pressed ? 1 : 0
                                    Behavior on scale {
                                        NumberAnimation { duration: Theme.anim; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.springBezier }
                                    }
                                }
                                MouseArea {
                                    id: scrubArea
                                    anchors.fill: parent
                                    anchors.topMargin: -6; anchors.bottomMargin: -6
                                    enabled: Media.canSeek
                                    hoverEnabled: true
                                    cursorShape: Media.canSeek ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    function fracAt(x: real): real { return Math.max(0, Math.min(1, x / width)); }
                                    onPressed: e => scrub.dragFrac = fracAt(e.x)
                                    onPositionChanged: e => { if (pressed) scrub.dragFrac = fracAt(e.x); }
                                    onReleased: e => { Media.seekFraction(fracAt(e.x)); scrub.dragFrac = -1; }
                                    onCanceled: scrub.dragFrac = -1
                                }
                            }
                            Txt {
                                Layout.preferredWidth: 38
                                text: pill.fmtTime(Media.length)
                                color: Qt.rgba(1, 1, 1, 0.6); font.pixelSize: 11
                                font.features: ({ "tnum": 1 })
                            }
                        }
                        RowLayout {
                            spacing: 4
                            Repeater {
                                model: [
                                    { i: "skip_previous", f: () => win.player?.previous(), ok: win.player?.canGoPrevious ?? true },
                                    { i: win.player?.isPlaying ? "pause" : "play_arrow", f: () => win.player?.togglePlaying(), big: true, ok: true },
                                    { i: "skip_next", f: () => win.player?.next(), ok: win.player?.canGoNext ?? true },
                                ]
                                Rectangle {
                                    id: ctl
                                    required property var modelData
                                    // 36 px mínimo clicable; el de reproducir, 44
                                    implicitWidth: modelData.big ? 44 : 36; implicitHeight: implicitWidth; radius: implicitWidth / 2
                                    opacity: modelData.ok ? 1 : 0.35
                                    color: modelData.big ? "white" : ctlArea.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent"
                                    scale: ctlArea.pressed ? 0.88 : 1
                                    Behavior on color { ColorAnimation { duration: Theme.animFast } }
                                    Behavior on scale {
                                        NumberAnimation { duration: Theme.anim; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.springBezier }
                                    }
                                    Icon { anchors.centerIn: parent; text: ctl.modelData.i; size: ctl.modelData.big ? 26 : 22; fill: 1; color: ctl.modelData.big ? Theme.surface : "white" }
                                    MouseArea {
                                        id: ctlArea
                                        anchors.fill: parent
                                        enabled: ctl.modelData.ok
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: ctl.modelData.f()
                                    }
                                }
                            }
                            Item { Layout.fillWidth: true }
                            Bars {}
                            // Acceso al resto del panel (rendimiento, clima, widgets), al lado del reproductor:
                            // al dejar el mouse encima un instante (o al tocarlo) baja el panel de siempre.
                            Rectangle {
                                id: dashBtn
                                implicitWidth: 36; implicitHeight: 36; radius: 18
                                color: dashArea.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.08)
                                scale: dashArea.pressed ? 0.92 : dashArea.containsMouse ? 1.08 : 1
                                Behavior on color { ColorAnimation { duration: Theme.animFast } }
                                Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
                                Icon { anchors.centerIn: parent; text: "space_dashboard"; size: 20; color: "white" }
                                MouseArea {
                                    id: dashArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onContainsMouseChanged: containsMouse ? dashDelay.restart() : dashDelay.stop()
                                    onClicked: { dashDelay.stop(); Shell.hoverDashboard(); }
                                }
                                Timer { id: dashDelay; interval: 250; onTriggered: Shell.hoverDashboard() }
                            }
                        }
                    }
                }
            }
        }
        SystemClock { id: clock; precision: SystemClock.Minutes }
    }
}
}
