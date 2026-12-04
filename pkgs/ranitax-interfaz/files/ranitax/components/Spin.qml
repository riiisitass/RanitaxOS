import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// Indicador giratorio (menú de sesión y bloqueo). Si existe una imagen propia en
// ~/.config/ranitax/gira.gif, .png o .webp, gira esa; si no, la marca del estilo.
Item {
    id: root

    property bool running: visible
    property bool showShadow: false
    implicitWidth: 120
    implicitHeight: 120

    readonly property string dir: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/ranitax/"
    readonly property var names: ["gira.gif", "gira.png", "gira.webp"]
    property int tryIndex: 0
    // qué archivos existen (así no se intenta abrir lo que no está)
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

    property real turn: 0
    property real bob: 0
    FrameAnimation {
        running: root.running
        onTriggered: {
            root.turn = (root.turn + frameTime * 150) % 360;     // una vuelta cada 2,4 s
            root.bob += frameTime * 4.2;
        }
    }

    Item {
        id: figure
        anchors.fill: parent
        y: -Math.abs(Math.sin(root.bob)) * root.height * 0.05
        transform: Rotation {
            origin.x: figure.width / 2
            origin.y: figure.height / 2
            axis { x: 0; y: 1; z: 0 }
            angle: root.turn
        }

        AnimatedImage {
            id: custom
            anchors.fill: parent
            visible: root.own
            source: root.running && root.tryIndex < root.names.length && root.found[root.tryIndex] ? "file://" + root.dir + root.names[root.tryIndex] : ""
            fillMode: Image.PreserveAspectFit
            cache: false
            playing: root.running
            // la siguiente extensión si esta no existe
            onStatusChanged: if (status === AnimatedImage.Error && root.tryIndex < root.names.length) Qt.callLater(() => root.tryIndex++)
        }
        Image {   // la marca del estilo actual
            anchors.fill: parent
            visible: !root.own
            source: Theme.mark
            sourceSize: Qt.size(160, 160)
            fillMode: Image.PreserveAspectFit
        }
    }
    // sombra opcional en el piso (oculta sobre fondos muy oscuros como el menú de sesión)
    Rectangle {
        visible: root.showShadow
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.bottom
        anchors.topMargin: -4
        width: root.width * (0.5 - 0.08 * Math.abs(Math.sin(root.bob)))
        height: width * 0.16
        radius: height / 2
        color: Qt.rgba(0, 0, 0, 0.3)
    }
}
