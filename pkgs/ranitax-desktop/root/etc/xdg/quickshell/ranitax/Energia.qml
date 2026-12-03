// RanitaxOS: menú de apagado (Super+X o el botón de la barra). Cinco botones grandes; flechas y Enter.
import QtQuick
import QtQuick.Layouts
import Quickshell

Capa {
    id: energia
    nombre: "energia"
    atenuado: 0.6

    property int elegido: 0
    readonly property var opciones: [
        { i: "󰌾", t: "Bloquear", c: "loginctl lock-session", color: Tema.azul },
        { i: "󰒲", t: "Suspender", c: "systemctl suspend", color: Tema.azul },
        { i: "󰍃", t: "Cerrar sesión", c: "hyprctl dispatch 'hl.dsp.exit()'", color: Tema.ambar },
        { i: "󰜉", t: "Reiniciar", c: "systemctl reboot", color: Tema.ambar },
        { i: "󰐥", t: "Apagar", c: "systemctl poweroff", color: Tema.rojo }
    ]

    function hacer(i) {
        Estado.cerrarTodo();
        Estado.ejecutar(opciones[i].c);
    }

    onAbiertaChanged: {
        if (abierta) {
            elegido = 0;
            foco.forceActiveFocus();
        }
    }

    Item {
        id: foco
        anchors.fill: parent
        focus: true
        Keys.onLeftPressed: energia.elegido = (energia.elegido + 4) % 5
        Keys.onRightPressed: energia.elegido = (energia.elegido + 1) % 5
        Keys.onReturnPressed: energia.hacer(energia.elegido)
        Keys.onEnterPressed: energia.hacer(energia.elegido)
        Keys.onEscapePressed: energia.cerrar()
    }

    ColumnLayout {
        anchors.centerIn: parent
        spacing: 26
        opacity: energia.progreso
        scale: 0.9 + 0.1 * energia.progreso

        Texto {
            Layout.alignment: Qt.AlignHCenter
            text: "¿Qué quieres hacer?"
            tam: 26
            font.weight: Font.DemiBold
            color: Tema.blanco
        }
        Texto {
            Layout.alignment: Qt.AlignHCenter
            text: Sistema.encendido ? "Encendido hace " + Sistema.encendido : ""
            color: Tema.texto2
        }

        Row {
            Layout.alignment: Qt.AlignHCenter
            spacing: 18

            Repeater {
                model: energia.opciones

                Tarjeta {
                    id: boton
                    required property var modelData
                    required property int index
                    readonly property bool elegido: energia.elegido === index

                    width: 132
                    height: 150
                    color: elegido ? Tema.alfa(modelData.color, 0.22) : Tema.vidrioFuerte
                    border.width: elegido ? 2 : 1
                    border.color: elegido ? modelData.color : Tema.borde
                    scale: elegido ? 1.06 : 1
                    Behavior on scale { NumberAnimation { duration: Tema.anim; easing.type: Easing.OutBack } }
                    Behavior on color { ColorAnimation { duration: Tema.anim } }

                    Column {
                        anchors.centerIn: parent
                        spacing: 14
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 62
                            height: 62
                            radius: 31
                            color: boton.elegido ? boton.modelData.color : Tema.superficie
                            Behavior on color { ColorAnimation { duration: Tema.anim } }
                            Icono {
                                anchors.centerIn: parent
                                text: boton.modelData.i
                                tam: 28
                                color: boton.elegido ? Tema.fondo : boton.modelData.color
                            }
                        }
                        Texto {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: boton.modelData.t
                            tam: 14
                            color: Tema.blanco
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: energia.elegido = boton.index
                        onClicked: energia.hacer(boton.index)
                    }
                }
            }
        }

        Texto {
            Layout.alignment: Qt.AlignHCenter
            text: "←  →  para elegir · Enter para confirmar · Esc para volver"
            tam: 12
            color: Tema.tenue
        }
    }
}
