import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// Indicador de marca (menú de sesión y bloqueo). Si existe una imagen propia en
// ~/.config/ranitax/gira.gif, .png o .webp, muestra esa; si no, la marca del estilo.
// Sin FrameAnimation en JS ni rotación 3D: en VM (llvmpipe) queda estático (0 % CPU).
Item {
    id: root

    property bool running: visible
    property bool showShadow: false
    implicitWidth: 120
    implicitHeight: 120

    readonly property bool reducedMotion: Quickshell.env("RANITAX_VIRTUALBOX") === "1" || Settings.windows.animations === "none"
    readonly property string dir: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/ranitax/"
    readonly property var names: ["gira.gif", "gira.png", "gira.webp"]
    property int tryIndex: 0
    property var found: [false, false, false]
    Process {
        running: root.running
        command: ["sh", "-c", "for f in \"$@\"; do [ -s \"$f\" ] && echo 1 || echo 0; done", "sh"].concat(root.names.map(n => root.dir + n))
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split("\n").map(x => x === "1");
                root.found = f;
                root.tryIndex = Math.max(0, f.indexOf(true));
            }
        }
    }
    readonly property bool own: custom.status === AnimatedImage.Ready

    Item {
        id: figure
        width: parent.width
        height: parent.height
        x: 0
        y: 0

        SequentialAnimation on y {
            running: root.running && !root.reducedMotion
            loops: Animation.Infinite
            NumberAnimation { from: 0; to: -6; duration: 1400; easing.type: Easing.InOutSine }
            NumberAnimation { from: -6; to: 0; duration: 1400; easing.type: Easing.InOutSine }
        }

        AnimatedImage {
            id: custom
            anchors.fill: parent
            visible: root.own
            source: root.running && root.tryIndex < root.names.length && root.found[root.tryIndex] ? "file://" + root.dir + root.names[root.tryIndex] : ""
            fillMode: Image.PreserveAspectFit
            cache: false
            playing: root.running && !root.reducedMotion
            onStatusChanged: if (status === AnimatedImage.Error && root.tryIndex < root.names.length) Qt.callLater(() => root.tryIndex++)
        }
        Image {
            anchors.fill: parent
            visible: !root.own
            source: Theme.mark
            sourceSize: Qt.size(160, 160)
            fillMode: Image.PreserveAspectFit
            cache: false
        }
    }

    Rectangle {
        visible: root.showShadow
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.bottom
        anchors.topMargin: -4
        width: root.width * 0.48
        height: width * 0.16
        radius: height / 2
        color: Theme.alpha(Theme.scrim, 0.3)
    }
}
