pragma ComponentBehavior: Bound
// RanitaxOS: tema de SDDM (Qt 6)
import QtQuick
import QtQuick.Controls.Basic

Rectangle {
    id: root
    implicitWidth: 1920
    implicitHeight: 1080
    color: "#1a1b26"

    readonly property real uiScale: Math.max(0.72, Math.min(1.35, Math.min(width / 1920, height / 1080)))
    function sc(px) { return Math.round(px * uiScale) }

    readonly property color fondo: "#1a1b26"
    readonly property color superficie: "#24283b"
    readonly property color borde: "#2f344d"
    readonly property color rana: config.accent ? config.accent : "#84b98e"
    readonly property color texto: "#c0caf5"
    readonly property color texto2: "#a9b1d6"
    readonly property color apagado: "#565f89"
    readonly property color rojo: "#f7768e"
    readonly property string bgSrc: String(config.background || "/usr/share/ranitax/sddm-bg.png")
    readonly property bool bgGif: /\.gif$/i.test(bgSrc)
    readonly property string formatoHora: config.clockFormat ? String(config.clockFormat) : "HH:mm"

    property date ahora: new Date()
    property bool editandoUsuario: userModel.count === 0
    property int indiceUsuario: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
    property string usuarioActual: userModel.lastUser || ""
    property string iconoActual: ""
    property bool listo: false

    function capitalizar(s) {
        return s && s.length > 0 ? s.charAt(0).toUpperCase() + s.slice(1) : s
    }

    function elegirUsuario(idx) {
        if (userModel.count <= 0)
            return
        var i = ((idx % userModel.count) + userModel.count) % userModel.count
        indiceUsuario = i
        var item = listaUsuarios.itemAtIndex(i) as FilaUsuario
        if (item) {
            usuarioActual = item.nombre
            iconoActual = item.icono
            usuarioCampo.text = item.nombre
        }
    }

    function entrar() {
        var u = editandoUsuario ? usuarioCampo.text.trim() : (usuarioActual || usuarioCampo.text.trim())
        if (!u) {
            editandoUsuario = true
            usuarioCampo.forceActiveFocus()
            return
        }
        sddm.login(u, clave.text, sesion.currentIndex)
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            aviso.text = "Contraseña incorrecta"
            clave.text = ""
            sacudida.restart()
            clave.forceActiveFocus()
        }
    }

    // Fila del modelo oculto: tipo con nombre para que elegirUsuario() lea nombre e ícono con tipos conocidos.
    component FilaUsuario: Item {
        required property int index
        required property string name
        required property string realName
        required property string icon
        readonly property string nombre: name
        readonly property string visibleName: realName !== "" ? realName : name
        readonly property string icono: icon
    }

    // Modelo oculto para leer nombre e ícono de userModel de forma estándar en Qt 6.
    ListView {
        id: listaUsuarios
        visible: false
        width: 1
        height: 1
        model: userModel
        delegate: FilaUsuario {
            Component.onCompleted: {
                if (name === userModel.lastUser || (userModel.lastUser === "" && index === 0)) {
                    root.indiceUsuario = index
                    root.usuarioActual = name
                    root.iconoActual = icon
                    usuarioCampo.text = name
                }
            }
        }
    }

    // Fondo estático o animado (GIF) configurado en theme.conf / theme.conf.user.
    Image {
        anchors.fill: parent
        visible: !root.bgGif
        source: root.bgGif ? "" : root.bgSrc
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: true
    }

    AnimatedImage {
        anchors.fill: parent
        visible: root.bgGif
        source: root.bgGif ? root.bgSrc : ""
        fillMode: Image.PreserveAspectCrop
        playing: visible
        asynchronous: true
    }

    // Velo muy sutil para garantizar contraste sobre cualquier fondo personalizado.
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.10, 0.11, 0.16, 0.22)
    }

    // Bloque central limpio sin caja opaca, con proporciones equilibradas.
    Column {
        id: bloque
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: root.listo ? -root.sc(28) : -root.sc(8)
        opacity: root.listo ? 1.0 : 0.0
        spacing: root.sc(14)

        Behavior on opacity { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
        Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 480; easing.type: Easing.OutCubic } }

        // Reloj y fecha grandes arriba.
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: root.sc(6)

            Text {
                id: reloj
                anchors.horizontalCenter: parent.horizontalCenter
                color: root.texto
                font.family: "Inter"
                font.pixelSize: root.sc(96)
                font.weight: Font.Light
                text: Qt.formatTime(root.ahora, root.formatoHora)
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                color: root.texto2
                font.family: "Inter"
                font.pixelSize: root.sc(20)
                text: root.capitalizar(Qt.locale("es_CL").toString(root.ahora, "dddd, d 'de' MMMM"))
            }
        }

        Item { width: 1; height: root.sc(18) }

        // Avatar circular (foto real del usuario o ranita de RanitaxOS por defecto) con pulso suave.
        Item {
            id: avatarWrap
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.sc(116)
            height: width

            Rectangle {
                id: halo
                anchors.centerIn: parent
                width: root.sc(126)
                height: width
                radius: width / 2
                color: "transparent"
                border.color: root.rana
                border.width: 2
                opacity: 0.35

                // Animación independiente (no «on opacity»): así el 0.35 inicial
                // sigue siendo el valor de arranque real y no un binding muerto
                // pisado por un value source. Pulso infinito 0.72↔0.28.
                SequentialAnimation {
                    running: true
                    loops: Animation.Infinite
                    NumberAnimation { target: halo; property: "opacity"; to: 0.72; duration: 2200; easing.type: Easing.InOutSine }
                    NumberAnimation { target: halo; property: "opacity"; to: 0.28; duration: 2200; easing.type: Easing.InOutSine }
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: Qt.rgba(0.14, 0.16, 0.23, 0.90)
                border.color: root.rana
                border.width: 2
                clip: true

                Image {
                    id: fotoUsuario
                    anchors.fill: parent
                    anchors.margins: 3
                    readonly property bool esGenerico: root.iconoActual.indexOf("/faces/.face.icon") >= 0
                    source: root.iconoActual !== "" && !esGenerico ? root.iconoActual : ""
                    fillMode: Image.PreserveAspectCrop
                    visible: !esGenerico && status === Image.Ready
                    smooth: true
                }

                Image {
                    anchors.centerIn: parent
                    width: root.sc(76)
                    height: width
                    source: "avatar.png"
                    fillMode: Image.PreserveAspectFit
                    visible: !fotoUsuario.visible
                    smooth: true
                }
            }
        }

        // Nombre del usuario (con selector si hay más de uno).
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: root.sc(14)
            visible: !root.editandoUsuario

            Text {
                visible: userModel.count > 1
                anchors.verticalCenter: parent.verticalCenter
                text: "‹"
                color: root.texto2
                font.family: "Inter"
                font.pixelSize: root.sc(24)
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.elegirUsuario(root.indiceUsuario - 1)
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.usuarioActual || "Usuario"
                color: root.texto
                font.family: "Inter"
                font.pixelSize: root.sc(24)
                font.weight: Font.DemiBold
            }

            Text {
                visible: userModel.count > 1
                anchors.verticalCenter: parent.verticalCenter
                text: "›"
                color: root.texto2
                font.family: "Inter"
                font.pixelSize: root.sc(24)
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.elegirUsuario(root.indiceUsuario + 1)
                }
            }
        }

        // Campo de usuario manual (cuando se pulsa «Cambiar de usuario»).
        TextField {
            id: usuarioCampo
            visible: root.editandoUsuario
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.width - 48, root.sc(350))
            height: root.sc(50)
            text: userModel.lastUser
            placeholderText: "Usuario"
            color: root.texto
            placeholderTextColor: root.apagado
            font.family: "Inter"
            font.pixelSize: root.sc(16)
            leftPadding: root.sc(20)
            rightPadding: root.sc(20)
            background: Rectangle {
                radius: height / 2
                color: Qt.rgba(0.10, 0.11, 0.16, 0.76)
                border.color: usuarioCampo.activeFocus ? root.rana : Qt.rgba(0.75, 0.79, 0.96, 0.25)
                border.width: usuarioCampo.activeFocus ? 2 : 1
            }
            KeyNavigation.tab: clave
            onAccepted: clave.forceActiveFocus()
        }

        // Píldora de contraseña con botón circular verde «→» y animación de sacudida al errar.
        Item {
            id: pildoraWrap
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.width - 48, root.sc(350))
            height: root.sc(52)

            property real offsetX: 0
            SequentialAnimation {
                id: sacudida
                NumberAnimation { target: pildoraWrap; property: "offsetX"; to: -8; duration: 45 }
                NumberAnimation { target: pildoraWrap; property: "offsetX"; to: 8; duration: 75 }
                NumberAnimation { target: pildoraWrap; property: "offsetX"; to: -5; duration: 65 }
                NumberAnimation { target: pildoraWrap; property: "offsetX"; to: 4; duration: 55 }
                NumberAnimation { target: pildoraWrap; property: "offsetX"; to: 0; duration: 45 }
            }

            TextField {
                id: clave
                x: pildoraWrap.offsetX
                width: pildoraWrap.width
                height: pildoraWrap.height
                echoMode: TextInput.Password
                placeholderText: "Contraseña"
                color: root.texto
                placeholderTextColor: root.apagado
                font.family: "Inter"
                font.pixelSize: root.sc(16)
                leftPadding: root.sc(20)
                rightPadding: root.sc(56)
                focus: true
                background: Rectangle {
                    radius: height / 2
                    color: Qt.rgba(0.10, 0.11, 0.16, 0.78)
                    border.color: clave.activeFocus ? root.rana : Qt.rgba(0.75, 0.79, 0.96, 0.25)
                    border.width: clave.activeFocus ? 2 : 1
                }
                KeyNavigation.tab: sesion
                onAccepted: root.entrar()
                onTextEdited: aviso.text = ""

                Button {
                    id: enviarBtn
                    anchors.right: parent.right
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.sc(40)
                    height: width
                    hoverEnabled: true
                    background: Rectangle {
                        radius: width / 2
                        color: root.rana
                        opacity: enviarBtn.pressed ? 0.78 : (enviarBtn.hovered ? 1.0 : 0.90)
                    }
                    contentItem: Text {
                        text: "→"
                        color: root.fondo
                        font.family: "Inter"
                        font.pixelSize: root.sc(18)
                        font.weight: Font.Bold
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: root.entrar()
                }
            }
        }

        // Enlace discreto para escribir otro usuario.
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.editandoUsuario ? "Volver a la cuenta" : "Cambiar de usuario"
            color: cambioArea.containsMouse ? root.rana : root.texto2
            font.family: "Inter"
            font.pixelSize: root.sc(15)
            MouseArea {
                id: cambioArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.editandoUsuario = !root.editandoUsuario
                    if (root.editandoUsuario)
                        usuarioCampo.forceActiveFocus()
                    else
                        clave.forceActiveFocus()
                }
            }
        }

        Text {
            id: aviso
            visible: text !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            color: root.rojo
            font.family: "Inter"
            font.pixelSize: 13
            text: ""
        }
    }

    // Selector de sesión abajo a la izquierda.
    Row {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.margins: 22
        spacing: 10

        ComboBox {
            id: sesion
            width: root.sc(240)
            height: root.sc(46)
            model: sessionModel
            textRole: "name"
            currentIndex: sessionModel.lastIndex
            font.family: "Inter"
            font.pixelSize: 15
            font.weight: Font.DemiBold
            contentItem: Text {
                leftPadding: root.sc(18)
                text: sesion.displayText
                color: root.texto
                font: sesion.font
                verticalAlignment: Text.AlignVCenter
            }
            background: Rectangle {
                radius: height / 2
                color: Qt.rgba(0.10, 0.11, 0.16, 0.72)
                border.color: sesion.activeFocus || sesion.hovered ? root.rana : Qt.rgba(0.75, 0.79, 0.96, 0.22)
                border.width: 1
            }
        }
    }

    // Solo Reiniciar y Apagar abajo a la derecha (botones circulares limpios).
    Row {
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.margins: 22
        spacing: 10

        Repeater {
            model: [
                { simbolo: "↻", etiqueta: "Reiniciar", accion: "reiniciar", visible: sddm.canReboot },
                { simbolo: "⏻", etiqueta: "Apagar", accion: "apagar", visible: sddm.canPowerOff }
            ]
            delegate: Button {
                id: boton
                required property var modelData
                visible: modelData.visible
                width: root.sc(46)
                height: width
                hoverEnabled: true
                ToolTip.visible: hovered
                ToolTip.text: boton.modelData.etiqueta
                contentItem: Text {
                    text: boton.modelData.simbolo
                    color: boton.hovered ? root.rana : root.texto
                    font.family: "Inter"
                    font.pixelSize: root.sc(19)
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    radius: width / 2
                    color: Qt.rgba(0.10, 0.11, 0.16, 0.74)
                    border.color: boton.hovered ? root.rana : Qt.rgba(0.75, 0.79, 0.96, 0.22)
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

    Component.onCompleted: {
        root.listo = true
        // Si no hay usuarios conocidos se arranca pidiendo el nombre; en ese
        // caso el foco debe ir al campo de usuario, no al de contraseña.
        if (root.editandoUsuario)
            usuarioCampo.forceActiveFocus()
        else
            clave.forceActiveFocus()
    }
}
