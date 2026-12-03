// RanitaxOS: bienvenida del primer inicio (como Mint Welcome o Fedora). La abre ranitax-welcome por IPC.
// "Listo" deja la marca ~/.config/ranitax/bienvenida-vista para no volver a mostrarla.
import QtQuick
import QtQuick.Layouts
import Quickshell

Capa {
    id: bienvenida
    nombre: "bienvenida"
    atenuado: 0.55

    readonly property var pasos: [
        { i: "󰚰", t: "Actualizar", d: "Trae lo último de Arch y RanitaxOS", a: "actualizar" },
        { i: "󰏖", t: "Tienda", d: "Apps con un clic (Flatpak y Arch)", a: "gnome-software" },
        { i: "󰊴", t: "Steam", d: "Tus juegos, con Proton listo", a: "steam" },
        { i: "󰒓", t: "Centro de control", d: "Wi-Fi, Bluetooth, sonido y más", a: "centro" },
        { i: "󰸉", t: "Fondo", d: "Elige tu charca favorita", a: "fondos" },
        { i: "󰌌", t: "Atajos", d: "Lo que hace cada tecla", a: "atajos" }
    ]

    function hacer(a) {
        if (a === "centro" || a === "fondos" || a === "atajos") {
            Estado.bienvenida = false;
            Estado.alternar(a);
        } else if (a === "actualizar") {
            Estado.terminal("Actualizar RanitaxOS", "ribbit update");
        } else {
            Estado.ejecutar(a);
        }
    }

    function listo() {
        Estado.ejecutar("mkdir -p \"$HOME/.config/ranitax\" && touch \"$HOME/.config/ranitax/bienvenida-vista\"");
        Estado.bienvenida = false;
    }

    Tarjeta {
        anchors.centerIn: parent
        width: 760
        height: col.implicitHeight + 64
        opacity: bienvenida.progreso
        scale: 0.94 + 0.06 * bienvenida.progreso
        radius: 30

        ColumnLayout {
            id: col
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 32
            spacing: 18

            Image {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 96
                Layout.preferredHeight: 96
                source: "file:///usr/share/pixmaps/ranitax-logo.png"
                sourceSize: Qt.size(192, 192)
                mipmap: true
                SequentialAnimation on y {
                    running: bienvenida.abierta
                    loops: Animation.Infinite
                    NumberAnimation { from: 0; to: -8; duration: 900; easing.type: Easing.OutQuad }
                    NumberAnimation { from: -8; to: 0; duration: 900; easing.type: Easing.InQuad }
                }
            }
            Texto {
                Layout.alignment: Qt.AlignHCenter
                text: "¡Bienvenido a RanitaxOS!"
                tam: 28
                font.weight: Font.Bold
                color: Tema.blanco
            }
            Texto {
                Layout.alignment: Qt.AlignHCenter
                text: "Tu escritorio está listo. Estos son buenos primeros saltos:"
                color: Tema.texto2
                tam: 14
            }

            GridLayout {
                Layout.fillWidth: true
                Layout.topMargin: 6
                columns: 3
                rowSpacing: 12
                columnSpacing: 12

                Repeater {
                    model: bienvenida.pasos
                    Rectangle {
                        id: paso
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 108
                        radius: Tema.radioMedio
                        color: zonaPaso.containsMouse ? Tema.superficie2 : Tema.superficie
                        scale: zonaPaso.pressed ? 0.97 : 1
                        Behavior on color { ColorAnimation { duration: Tema.anim } }
                        Behavior on scale { NumberAnimation { duration: 120 } }

                        Column {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.margins: 16
                            spacing: 6
                            Icono { text: paso.modelData.i; tam: 24; color: Tema.verde }
                            Texto { width: parent.width; text: paso.modelData.t; font.weight: Font.DemiBold; color: Tema.blanco; tam: 14 }
                            Texto { width: parent.width; text: paso.modelData.d; tam: 11; color: Tema.texto2; wrapMode: Text.Wrap; maximumLineCount: 2 }
                        }
                        MouseArea {
                            id: zonaPaso
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: bienvenida.hacer(paso.modelData.a)
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 6
                Texto { text: "Puedes volver a abrir esto con: ranitax-welcome --siempre"; tam: 11; color: Tema.tenue; Layout.fillWidth: true }
                Rectangle {
                    implicitWidth: textoListo.implicitWidth + 40
                    implicitHeight: 42
                    radius: 21
                    color: zonaListo.containsMouse ? Tema.verdeClaro : Tema.verde
                    Behavior on color { ColorAnimation { duration: Tema.anim } }
                    Texto { id: textoListo; anchors.centerIn: parent; text: "Listo, ¡a saltar! 🐸"; color: Tema.fondo; font.weight: Font.DemiBold; tam: 14 }
                    MouseArea { id: zonaListo; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: bienvenida.listo() }
                }
            }
        }
    }
}
