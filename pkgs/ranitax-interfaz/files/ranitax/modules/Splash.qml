import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services

// Pantalla de carga al iniciar sesión: continúa el fondo #1a1b26 y el anillo verde de Plymouth/SDDM
// mientras el escritorio carga en segundo plano, y luego se desvanece y destruye sus ventanas.
Scope {
    id: root

    required property bool desktopReady       // el resto del shell ya cargó
    signal sessionStarted                     // la pantalla se fue: es el inicio de la sesión

    readonly property string marker: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/ranitax-session-ready"
    property bool needed: false
    property bool checked: false
    property bool leaving: false
    property bool minTimePassed: false
    property bool gone: false

    // ¿Es el inicio de la sesión? (si el marcador no existe)
    Process {
        running: true
        command: ["sh", "-c", "[ -e \"$1\" ]", "sh", root.marker]
        onExited: code => {
            root.needed = code !== 0 && !Quickshell.env("RANITAX_NO_SPLASH");
            root.checked = true;
        }
    }
    Process { id: mark; command: ["sh", "-c", ": > \"$1\"", "sh", root.marker] }

    Timer { running: root.needed; interval: 1100; onTriggered: root.minTimePassed = true }
    // espera a que el escritorio esté listo (y un respiro para que pinte su primer cuadro)
    Timer {
        running: root.needed && root.desktopReady && root.minTimePassed && !root.leaving
        interval: 300
        onTriggered: { root.leaving = true; mark.running = true; root.sessionStarted(); }
    }
    // Al terminar el fundido de salida, destruye el LazyLoader y sus PanelWindow por completo
    Timer {
        running: root.leaving && !root.gone
        interval: 560
        onTriggered: root.gone = true
    }

    LazyLoader {
        active: root.needed && !root.gone
        onActiveChanged: if (!active) Qt.callLater(gc)

        Variants {
            model: Quickshell.screens

            PanelWindow {
                id: win
                required property ShellScreen modelData
                readonly property bool isPrimary: Shell.isPrimaryScreen(modelData)

                screen: modelData
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.namespace: "ranitax-splash"
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                anchors { top: true; bottom: true; left: true; right: true }
                color: "transparent"

                Item {
                    anchors.fill: parent
                    opacity: root.leaving ? 0 : 1
                    Behavior on opacity { NumberAnimation { duration: 500; easing.type: Easing.InOutCubic } }

                    Rectangle {
                        anchors.fill: parent
                        color: Theme.surface
                    }

                    // En la pantalla principal: anillo verde (mismo de Plymouth) + marca RanitaxOS
                    Item {
                        visible: win.isPrimary
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -24
                        width: 240; height: 240
                        scale: root.leaving ? 1.06 : 1.0
                        Behavior on scale { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }

                        Image {
                            id: ring
                            anchors.fill: parent
                            source: "file:///usr/share/plymouth/themes/ranitax/anillo.png"
                            sourceSize: Qt.size(256, 256)
                            fillMode: Image.PreserveAspectFit
                            cache: false
                            asynchronous: true
                            onStatusChanged: {
                                if (status === Image.Error && source.toString().indexOf("splash-anillo.svg") < 0)
                                    source = Quickshell.shellDir + "/assets/splash-anillo.svg";
                            }
                            RotationAnimator on rotation {
                                from: 0
                                to: 360
                                duration: 1600
                                loops: Animation.Infinite
                                running: win.isPrimary && !root.leaving && Settings.windows.animations !== "none"
                            }
                        }

                        Image {
                            anchors.centerIn: parent
                            width: 152; height: 152
                            source: Theme.mark
                            sourceSize: Qt.size(256, 256)
                            fillMode: Image.PreserveAspectFit
                            cache: false
                        }
                    }

                    Text {
                        visible: win.isPrimary
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.verticalCenter
                        anchors.topMargin: 120
                        text: "Preparando tu escritorio…"
                        font.family: Theme.font
                        font.pixelSize: Theme.textNormal + 2
                        color: Theme.fgMuted
                    }
                }
            }
        }
    }
}
