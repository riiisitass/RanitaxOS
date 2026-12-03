// Ajuste rápido del centro de control (como los de GNOME, Android o Windows 11): ícono, nombre y estado.
// Clic: enciende/apaga. La flecha (si hay "conMas") abre las opciones de ese ajuste.
import QtQuick

Rectangle {
    id: tile

    property string icono
    property string titulo
    property string detalle
    property bool encendido: false
    property bool conMas: false

    signal alternar
    signal mas

    implicitHeight: 64
    radius: Tema.radioMedio
    color: encendido ? Tema.verde : zona.containsMouse ? Tema.superficie2 : Tema.superficie
    scale: zona.pressed ? 0.97 : 1

    Behavior on color { ColorAnimation { duration: Tema.anim } }
    Behavior on scale { NumberAnimation { duration: 120 } }

    MouseArea {
        id: zona
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: tile.alternar()
    }

    Rectangle {
        id: circulo
        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        width: 38
        height: 38
        radius: 19
        color: tile.encendido ? Tema.alfa(Tema.fondo, 0.14) : Tema.superficie2
        Icono {
            anchors.centerIn: parent
            text: tile.icono
            tam: 18
            color: tile.encendido ? Tema.fondo : Tema.texto
        }
    }

    Column {
        anchors.left: circulo.right
        anchors.leftMargin: 10
        anchors.right: flecha.visible ? flecha.left : parent.right
        anchors.rightMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1
        Texto {
            width: parent.width
            text: tile.titulo
            font.weight: Font.DemiBold
            color: tile.encendido ? Tema.fondo : Tema.blanco
        }
        Texto {
            width: parent.width
            text: tile.detalle
            tam: 11
            color: tile.encendido ? Tema.alfa(Tema.fondo, 0.75) : Tema.texto2
        }
    }

    Rectangle {
        id: flecha
        visible: tile.conMas
        anchors.right: parent.right
        anchors.rightMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        width: 30
        height: 30
        radius: 15
        color: zonaMas.containsMouse ? Tema.alfa(tile.encendido ? Tema.fondo : Tema.texto, 0.14) : "transparent"
        Icono {
            anchors.centerIn: parent
            text: "󰅂"
            tam: 16
            color: tile.encendido ? Tema.fondo : Tema.texto2
        }
        MouseArea {
            id: zonaMas
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: tile.mas()
        }
    }
}
