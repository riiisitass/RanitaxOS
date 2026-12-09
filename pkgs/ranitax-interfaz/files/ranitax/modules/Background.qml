import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Services.UPower
import Quickshell.Wayland
import qs.services
import qs.components

// Fondo de pantalla en cada monitor. Al cambiarlo, el nuevo aparece con un fundido de opacidad (antes un
// círculo enmascarado: redibujaba dos texturas de pantalla completa por cuadro y daba tirones).
Variants {
    model: Quickshell.screens

    PanelWindow {
        id: win

        required property ShellScreen modelData
        // «ranitax:live» = fondo vivo (Charca viva, components/LiveWallpaper.qml); si no, una imagen
        readonly property bool live: Settings.appearance.wallpaper === "ranitax:live"
        // la imagen que aparece con el fundido (en los fondos animados, un cuadro fijo del video)
        readonly property string source: !live && Settings.appearance.wallpaper ? Settings.stillUrl(Settings.appearance.wallpaper) : ""
        // Fondos animados (video o GIF): se pausan con juegos o videos a pantalla completa,
        // el Modo juego, la batería baja o la pantalla bloqueada
        readonly property string wall: Settings.appearance.wallpaper
        readonly property bool anim: Settings.isAnimated(wall)
        readonly property var battery: UPower.displayDevice
        readonly property bool lowBattery: (battery?.isLaptopBattery ?? false) && (battery?.percentage ?? 1) < 0.2
                                           && UPower.onBattery
        readonly property bool secondary: !Shell.isPrimaryScreen(modelData)
        readonly property bool paused: Shell.gameMode || (Wm.active?.fullscreen ?? false) || lowBattery || Shell.locked || secondary
        property bool revealing: false

        screen: modelData
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.namespace: "ranitax-background"
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: Theme.surface

        Component.onCompleted: under.source = source
        onSourceChanged: {
            if (!under.source.toString() || Theme.animMult === 0)
                under.source = source;
            else
                over.source = source;
        }

        component Wall: Image {
            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
            sourceSize: win.width > 0 && win.height > 0 ? Qt.size(win.width, win.height) : Qt.size(1920, 1080)
        }

        // el fondo actual
        Wall { id: under; visible: !win.live }

        // el fondo animado, encima del cuadro fijo (solo en monitor principal para no duplicar decodificación)
        // En el Modo Juego el video o GIF se descarga (decodificador y cuadros fuera de la memoria) y queda el
        // cuadro fijo de abajo; antes solo se pausaba y seguía ocupando memoria.
        Loader {
            id: animLayer
            anchors.fill: parent
            active: win.anim && !win.live && !win.secondary && !Shell.gameMode
            sourceComponent: !win.anim ? null : Settings.isVideo(win.wall) ? videoC : gifC
            property bool ready: false
            opacity: ready && !win.revealing ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 450 } }
            onSourceComponentChanged: ready = false
            onActiveChanged: ready = false
        }
        Component {
            id: videoC
            Video {
                source: "file://" + win.wall
                fillMode: VideoOutput.PreserveAspectCrop
                loops: MediaPlayer.Infinite
                muted: true
                autoPlay: true
                readonly property bool hold: win.paused
                onHoldChanged: hold ? pause() : play()
                onPlaybackStateChanged: if (playbackState === MediaPlayer.PlayingState) animLayer.ready = true
                onSourceChanged: animLayer.ready = false
            }
        }
        Component {
            id: gifC
            AnimatedImage {
                source: /\.gif$/i.test(win.wall) ? "file://" + win.wall : ""
                fillMode: Image.PreserveAspectCrop
                cache: false
                playing: !win.paused
                onStatusChanged: animLayer.ready = status === Image.Ready
            }
        }

        // el fondo nuevo: se carga escondido y aparece encima; al terminar pasa a ser el de abajo
        Wall {
            id: over
            visible: opacity > 0 && !win.live
            opacity: 0
            onStatusChanged: {
                if (status === Image.Ready && source.toString() === win.source) {
                    win.revealing = true;
                    fade.restart();
                }
            }
        }
        NumberAnimation {
            id: fade
            target: over
            property: "opacity"
            from: 0
            to: 1
            duration: Math.round(700 * Math.max(0.5, Theme.animMult))
            easing.type: Easing.InOutQuad
            onFinished: under.source = over.source
        }
        Connections {
            target: under
            function onStatusChanged() {
                if (under.status === Image.Ready && under.source === over.source) {
                    win.revealing = false;
                    over.opacity = 0;
                    over.source = "";
                }
            }
        }

        // Fondo vivo: se pausa con juegos, ventanas a pantalla completa o maximizadas,
        // el modo juego o la pantalla bloqueada, para no gastar batería ni gráfica.
        LazyLoader {
            active: win.live
            LiveWallpaper {
                parent: win.contentItem
                anchors.fill: parent
                running: !win.secondary && !Shell.gameMode && !Shell.locked && !(Wm.active?.fullscreen ?? false) && !(Wm.active?.maximized ?? false)
                         && Settings.windows.animations !== "none"
            }
        }

        // «Hora dorada»: al atardecer (con «Al atardecer» puesto) el fondo vira a tonos cálidos,
        // como la luz dorada de la tarde sobre la charca. Interruptor en Personalizar → Fondo y colores.
        // El Loader solo existe durante la franja: fuera de ella (o apagado) no hay coste.
        Loader {
            active: NightLight.goldenHour
            anchors.fill: parent
            z: 50
            sourceComponent: Rectangle {
                opacity: 0
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.rgba(1.0, 0.70, 0.36, 0.22) }
                    GradientStop { position: 0.55; color: Qt.rgba(1.0, 0.60, 0.33, 0.11) }
                    GradientStop { position: 1; color: Qt.rgba(1.0, 0.46, 0.28, 0.03) }
                }
                Component.onCompleted: opacity = 1
                Behavior on opacity { NumberAnimation { duration: 1600; easing.type: Easing.InOutCubic } }
            }
        }
    }
}
