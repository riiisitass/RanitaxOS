pragma ComponentBehavior: Bound
// RanitaxOS: tema de SDDM (Qt 6)
import QtQuick
import QtQuick.Controls.Basic

Rectangle {
    id: root
    width: 1920
    height: 1080
    color: "#1a1b26"

    readonly property color superficie: "#24283b"
    readonly property color borde: "#2f344d"
    readonly property color rana: "#84b98e"
    readonly property color texto: "#c0caf5"
    readonly property color texto2: "#a9b1d6"
    readonly property color apagado: "#565f89"
    readonly property color rojo: "#f7768e"
    // hora actual: la renueva el Timer de abajo (si no, el reloj queda congelado al abrir SDDM)
    property date ahora: new Date()

    function entrar() {
        sddm.login(usuario.text, clave.text, sesion.currentIndex)
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            aviso.text = "Contraseña incorrecta"
            clave.text = ""
            clave.forceActiveFocus()
        }
    }

    Image {
        anchors.fill: parent
        source: config.background
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }

    // Tarjeta translúcida: contraste limpio para el reloj y los campos aunque el fondo
    // tenga detalles o luces. Sin efectos de desenfoque (el greeter no siempre los soporta).
    Rectangle {
        id: tarjeta
        anchors.centerIn: parent
        // Más arriba del centro: deja ver la parte baja del fondo (la rana de "noche").
        anchors.verticalCenterOffset: -root.height * 0.12
        width: columna.width + 72
        height: columna.implicitHeight + 72
        radius: 24
        color: Qt.rgba(0.10, 0.11, 0.16, 0.72)
        border.color: Qt.rgba(0.75, 0.79, 0.96, 0.14)
        border.width: 1

        Column {
            id: columna
            anchors.centerIn: parent
            spacing: 18
            width: 360

            Image {
                anchors.horizontalCenter: parent.horizontalCenter
                // PNG y no SVG: el SVG necesitaría el plugin qt6-svg.
                source: "file:///usr/share/pixmaps/ranitax-logo.png"
                sourceSize.width: 180
                sourceSize.height: 180
            }

            Text {
                id: reloj
                anchors.horizontalCenter: parent.horizontalCenter
                color: root.texto
                font.family: "Inter"
                font.pixelSize: 72
                font.weight: Font.Light
                text: Qt.formatTime(root.ahora, "HH:mm")
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                color: root.texto2
                font.family: "Inter"
                font.pixelSize: 18
                text: Qt.locale("es_CL").toString(root.ahora, "dddd d 'de' MMMM")
            }

            Item { width: 1; height: 12 }

            TextField {
                id: usuario
                width: parent.width
                height: 48
                text: userModel.lastUser
                placeholderText: "Usuario"
                color: root.texto
                placeholderTextColor: root.apagado
                font.family: "Inter"
                font.pixelSize: 16
                horizontalAlignment: TextInput.AlignHCenter
                background: Rectangle {
                    radius: 12
                    color: Qt.rgba(0.14, 0.16, 0.23, 0.85)
                    border.color: usuario.activeFocus ? root.rana : root.borde
                    border.width: usuario.activeFocus ? 2 : 1
                }
                KeyNavigation.tab: clave
                onAccepted: clave.forceActiveFocus()
            }

            TextField {
                id: clave
                width: parent.width
                height: 48
                echoMode: TextInput.Password
                placeholderText: "Contraseña"
                color: root.texto
                placeholderTextColor: root.apagado
                font.family: "Inter"
                font.pixelSize: 16
                horizontalAlignment: TextInput.AlignHCenter
                focus: true
                background: Rectangle {
                    radius: 12
                    color: Qt.rgba(0.14, 0.16, 0.23, 0.85)
                    border.color: clave.activeFocus ? root.rana : root.borde
                    border.width: clave.activeFocus ? 2 : 1
                }
                KeyNavigation.tab: sesion
                onAccepted: root.entrar()
                onTextEdited: aviso.text = ""
            }

            Text {
                id: aviso
                visible: text !== ""   // vacío no suma espacio abajo en la tarjeta
                anchors.horizontalCenter: parent.horizontalCenter
                color: root.rojo
                font.family: "Inter"
                font.pixelSize: 14
                text: ""
            }
        }
    }

    Row {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.margins: 24
        spacing: 10

        ComboBox {
            id: sesion
            width: 260
            height: 40
            model: sessionModel
            textRole: "name"
            currentIndex: sessionModel.lastIndex
            font.family: "Inter"
            contentItem: Text {
                leftPadding: 12
                text: sesion.displayText
                color: root.texto
                font: sesion.font
                verticalAlignment: Text.AlignVCenter
            }
            background: Rectangle {
                radius: 10
                color: root.superficie
                border.color: sesion.activeFocus ? root.rana : root.borde
                border.width: 1
            }
        }
    }

    Row {
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.margins: 24
        spacing: 10

        Repeater {
            model: [
                { etiqueta: "Reiniciar", accion: "reiniciar", visible: sddm.canReboot },
                { etiqueta: "Apagar", accion: "apagar", visible: sddm.canPowerOff }
            ]
            delegate: Button {
                id: boton
                required property var modelData
                visible: modelData.visible
                width: 120
                height: 40
                font.family: "Inter"
                contentItem: Text {
                    text: boton.modelData.etiqueta
                    color: boton.hovered ? root.rana : root.texto
                    font: boton.font
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    radius: 10
                    color: root.superficie
                    border.color: boton.hovered ? root.rana : root.borde
                    border.width: 1
                }
                onClicked: boton.modelData.accion === "apagar" ? sddm.powerOff() : sddm.reboot()
            }
        }
    }

    // Reloj y fecha vivos: cada 15 s basta para que el minuto cambie a tiempo.
    Timer {
        interval: 15000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.ahora = new Date()
    }

    Component.onCompleted: clave.forceActiveFocus()
}
