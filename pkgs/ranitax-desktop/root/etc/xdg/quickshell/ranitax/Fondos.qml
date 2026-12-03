// RanitaxOS: selector de fondo de pantalla (Super+W) con miniaturas. Muestra los fondos de RanitaxOS y las
// imágenes de ~/Imágenes y ~/Pictures. Al elegir, reescribe ~/.config/hypr/hyprpaper.conf y Fondo.qml
// hace el fundido (el mismo archivo sirve de respaldo para hyprpaper/swaybg si la interfaz no arranca).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

Capa {
    id: fondos
    nombre: "fondos"
    atenuado: 0.3

    property var imagenes: []

    onAbiertaChanged: {
        if (abierta)
            buscar.running = true;
    }

    function elegir(ruta) {
        Quickshell.execDetached(["sh", "-c", "mkdir -p \"$HOME/.config/hypr\" && printf '# RanitaxOS: fondo de pantalla (Super+W para elegir otro)\\nwallpaper {\\n    monitor =\\n    path = %s\\n    fit_mode = cover\\n}\\n' \"$1\" > \"$HOME/.config/hypr/hyprpaper.conf\"", "sh", ruta]);
    }

    Process {
        id: buscar
        command: ["sh", "-c", "find /usr/share/backgrounds/ranitax \"$HOME/Imágenes\" \"$HOME/Pictures\" -maxdepth 1 -type f \\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \\) 2>/dev/null | sort"]
        stdout: StdioCollector {
            onStreamFinished: fondos.imagenes = this.text.split("\n").filter(l => l.length > 0)
        }
    }

    Tarjeta {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 96
        width: Math.min(1100, fondos.width - 80)
        height: 280
        opacity: fondos.progreso
        transform: Translate { y: 30 * (1 - fondos.progreso) }
        radius: 28

        Texto {
            x: 26
            y: 20
            text: "󰸉  Fondo de pantalla"
            tam: 17
            font.weight: Font.DemiBold
            color: Tema.blanco
        }

        ListView {
            id: tira
            x: 20
            y: 62
            width: parent.width - 40
            height: 190
            orientation: ListView.Horizontal
            spacing: 14
            clip: true
            model: fondos.imagenes

            delegate: Item {
                id: miniatura
                required property string modelData
                width: 300
                height: 180

                Rectangle {
                    id: marco
                    anchors.fill: parent
                    anchors.margins: zona.containsMouse ? 0 : 6
                    radius: Tema.radioMedio
                    color: Tema.superficie
                    border.width: 3
                    border.color: zona.containsMouse ? Tema.verde : "transparent"
                    clip: true
                    Behavior on anchors.margins { NumberAnimation { duration: Tema.anim; easing.type: Easing.OutCubic } }

                    Image {
                        anchors.fill: parent
                        anchors.margins: 3
                        source: "file://" + miniatura.modelData
                        sourceSize: Qt.size(400, 240)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                }
                Rectangle {
                    anchors.bottom: marco.bottom
                    anchors.horizontalCenter: marco.horizontalCenter
                    anchors.bottomMargin: 10
                    width: nombreFondo.implicitWidth + 20
                    height: 24
                    radius: 12
                    color: Tema.vidrioFuerte
                    opacity: zona.containsMouse ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Tema.anim } }
                    Texto {
                        id: nombreFondo
                        anchors.centerIn: parent
                        text: miniatura.modelData.split("/").pop().replace(/\.[^.]+$/, "")
                        tam: 11
                    }
                }
                MouseArea {
                    id: zona
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: fondos.elegir(miniatura.modelData)
                }
            }
        }
    }
}
