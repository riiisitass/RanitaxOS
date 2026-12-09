pragma ComponentBehavior: Bound
// RanitaxOS: tema de SDDM (Qt 6). Mismo lenguaje visual que la pantalla de bloqueo (LockSurface.qml de la
// interfaz): hora protagonista, medallón del usuario con halo, píldora de contraseña y la firma abajo.
// Sin QtQuick.Effects ni SVG: el greeter corre también por software.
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
    // formato de theme.conf (clockFormat): con «h» sin «H» la hora va en 12 h con AM/PM, como en el bloqueo
    readonly property string formatoHora: config.clockFormat ? String(config.clockFormat) : "HH:mm"
    readonly property bool h24: formatoHora.indexOf("H") >= 0 || formatoHora.indexOf("h") < 0

    property date ahora: new Date()
    property bool editandoUsuario: userModel.count === 0
    property int indiceUsuario: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
    property string usuarioActual: userModel.lastUser || ""
    property string nombreVisible: ""
    property string iconoActual: ""
    property bool listo: false
    property bool error: false

    function elegirUsuario(idx) {
        if (userModel.count <= 0)
            return
        var i = ((idx % userModel.count) + userModel.count) % userModel.count
        indiceUsuario = i
        var item = listaUsuarios.itemAtIndex(i) as FilaUsuario
        if (item) {
            usuarioActual = item.nombre
            nombreVisible = item.visibleName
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
        error = false
        sddm.login(u, clave.text, sesion.currentIndex)
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            aviso.text = "Contraseña incorrecta"
            root.error = true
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
                    root.nombreVisible = visibleName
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
        color: Qt.rgba(0.10, 0.11, 0.16, 0.26)
    }

    Column {
        id: bloque
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: root.listo ? -root.sc(24) : -root.sc(4)
        opacity: root.listo ? 1.0 : 0.0
        spacing: 0

        Behavior on opacity { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
        Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 480; easing.type: Easing.OutCubic } }

        // Hora: horas grandes en verde y los minutos más chicos, arriba a la derecha (sin «:»).
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: root.sc(14)

            Text {
                id: horas
                text: Qt.formatTime(root.ahora, root.h24 ? "HH" : "hh")
                color: root.rana
                font.family: "Inter"
                font.pixelSize: root.sc(172)
                font.weight: Font.Black
                font.letterSpacing: -root.sc(5)
                font.features: { "tnum": 1 }
                lineHeightMode: Text.FixedHeight
                lineHeight: root.sc(176)
                verticalAlignment: Text.AlignVCenter
            }

            Column {
                anchors.top: parent.top
                anchors.topMargin: root.sc(22)
                spacing: root.sc(6)

                Text {
                    text: Qt.formatTime(root.ahora, "mm")
                    color: root.texto
                    font.family: "Inter"
                    font.pixelSize: root.sc(86)
                    font.weight: Font.Black
                    font.letterSpacing: -root.sc(2)
                    font.features: { "tnum": 1 }
                    lineHeightMode: Text.FixedHeight
                    lineHeight: root.sc(88)
                    verticalAlignment: Text.AlignVCenter
                }

                Rectangle {
                    visible: !root.h24
                    width: ampm.implicitWidth + root.sc(18)
                    height: root.sc(44)
                    radius: root.sc(14)
                    color: Qt.rgba(0.18, 0.20, 0.30, 0.82)
                    Text {
                        id: ampm
                        anchors.centerIn: parent
                        text: root.ahora.getHours() < 12 ? "AM" : "PM"
                        color: root.texto
                        font.family: "Inter"
                        font.pixelSize: root.sc(26)
                        font.weight: Font.Black
                    }
                }
            }
        }

        // Fecha en mayúsculas compactas: «MIÉRCOLES · 9 DIC».
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.ahora.toLocaleDateString(Qt.locale("es_CL"), "dddd · d MMM").replace(/\./g, "").toUpperCase()
            color: root.texto
            font.family: "Inter"
            font.pixelSize: root.sc(20)
            font.weight: Font.Bold
            font.letterSpacing: root.sc(2)
        }

        Item { width: 1; height: root.sc(32) }

        // Medallón del usuario (su foto o la ranita) con un halo suave que respira.
        Item {
            id: avatarWrap
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.sc(176)
            height: width

            Rectangle {
                id: halo
                anchors.centerIn: parent
                width: root.sc(200)
                height: width
                radius: width / 2
                color: root.error ? root.rojo : root.rana
                opacity: 0.16
                Behavior on color { ColorAnimation { duration: 300 } }

                // Animación independiente (no «on opacity»): el valor inicial sigue siendo el de arranque real.
                SequentialAnimation {
                    running: true
                    loops: Animation.Infinite
                    NumberAnimation { target: halo; property: "opacity"; to: 0.26; duration: 2400; easing.type: Easing.InOutSine }
                    NumberAnimation { target: halo; property: "opacity"; to: 0.12; duration: 2400; easing.type: Easing.InOutSine }
                }
            }

            Rectangle {
                id: medallon
                anchors.fill: parent
                radius: width / 2
                color: root.superficie
                border.width: root.sc(3)
                border.color: root.error ? root.rojo : Qt.rgba(root.rana.r, root.rana.g, root.rana.b, 0.7)
                Behavior on border.color { ColorAnimation { duration: 240 } }

                // Foto del usuario (AccountsService o ~/.face.icon) recortada en círculo con Canvas: sin efectos.
                // La Image oculta solo da el tamaño original para recortarla «cubriendo» el círculo.
                Image {
                    id: foto
                    visible: false
                    readonly property bool generica: root.iconoActual === "" || root.iconoActual.indexOf("/faces/.face.icon") >= 0
                    source: generica ? "" : root.iconoActual
                    asynchronous: true
                    cache: false
                    onStatusChanged: if (status === Image.Ready) recorte.loadImage(source)
                }

                Canvas {
                    id: recorte
                    anchors.fill: parent
                    anchors.margins: root.sc(6)
                    property bool lista: false
                    visible: lista
                    onImageLoaded: { lista = isImageLoaded(foto.source); requestPaint() }
                    onWidthChanged: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d")
                        ctx.reset()
                        var iw = foto.implicitWidth, ih = foto.implicitHeight
                        if (!lista || iw <= 0 || ih <= 0)
                            return
                        var w = width, h = height
                        var s = Math.max(w / iw, h / ih)
                        ctx.save()
                        ctx.beginPath()
                        ctx.arc(w / 2, h / 2, Math.min(w, h) / 2, 0, 2 * Math.PI)
                        ctx.closePath()
                        ctx.clip()
                        ctx.drawImage(foto.source, (w - iw * s) / 2, (h - ih * s) / 2, iw * s, ih * s)
                        ctx.restore()
                    }
                }

                Image {
                    anchors.centerIn: parent
                    width: root.sc(112)
                    height: width
                    source: "avatar.png"
                    fillMode: Image.PreserveAspectFit
                    visible: !recorte.visible
                    smooth: true
                }
            }
        }

        Item { width: 1; height: root.sc(26) }

        // Campo de usuario manual (al pulsar «Cambiar de usuario» o si SDDM no conoce a nadie).
        TextField {
            id: usuarioCampo
            visible: root.editandoUsuario
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.width - 48, root.sc(340))
            height: root.sc(52)
            text: userModel.lastUser
            placeholderText: "Usuario"
            color: root.texto
            placeholderTextColor: root.apagado
            font.family: "Inter"
            font.pixelSize: root.sc(16)
            leftPadding: root.sc(22)
            rightPadding: root.sc(22)
            verticalAlignment: TextInput.AlignVCenter
            background: Rectangle {
                radius: height / 2
                color: Qt.rgba(0.14, 0.16, 0.23, 0.80)
                border.color: usuarioCampo.activeFocus ? Qt.rgba(root.rana.r, root.rana.g, root.rana.b, 0.7) : Qt.rgba(0.93, 0.95, 0.99, 0.10)
                border.width: usuarioCampo.activeFocus ? 2 : 1
            }
            KeyNavigation.tab: clave
            onAccepted: clave.forceActiveFocus()
        }

        Item { width: 1; height: root.editandoUsuario ? root.sc(12) : 0 }

        // Píldora de contraseña: fondo oscuro translúcido, borde sutil y el botón de entrar integrado.
        Item {
            id: pildoraWrap
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.width - 48, root.sc(340))
            height: root.sc(54)

            property real offsetX: 0
            SequentialAnimation {
                id: sacudida
                NumberAnimation { target: pildoraWrap; property: "offsetX"; to: -16; duration: 45 }
                NumberAnimation { target: pildoraWrap; property: "offsetX"; to: 14; duration: 70 }
                NumberAnimation { target: pildoraWrap; property: "offsetX"; to: -9; duration: 60 }
                NumberAnimation { target: pildoraWrap; property: "offsetX"; to: 5; duration: 50 }
                NumberAnimation { target: pildoraWrap; property: "offsetX"; to: 0; duration: 45 }
            }

            TextField {
                id: clave
                x: pildoraWrap.offsetX
                width: pildoraWrap.width
                height: pildoraWrap.height
                echoMode: TextInput.Password
                placeholderText: "Escribe tu contraseña"
                color: root.texto
                placeholderTextColor: root.apagado
                font.family: "Inter"
                font.pixelSize: root.sc(16)
                leftPadding: root.sc(24)
                rightPadding: root.sc(56)
                verticalAlignment: TextInput.AlignVCenter
                focus: true
                background: Rectangle {
                    radius: height / 2
                    color: Qt.rgba(0.14, 0.16, 0.23, 0.80)
                    border.color: root.error ? root.rojo : clave.activeFocus ? Qt.rgba(root.rana.r, root.rana.g, root.rana.b, 0.7) : Qt.rgba(0.93, 0.95, 0.99, 0.10)
                    border.width: clave.activeFocus || root.error ? 2 : 1
                    Behavior on border.color { ColorAnimation { duration: 200 } }
                }
                KeyNavigation.tab: sesion
                onAccepted: root.entrar()
                onTextEdited: { aviso.text = ""; root.error = false }

                Button {
                    id: enviarBtn
                    anchors.right: parent.right
                    anchors.rightMargin: root.sc(7)
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.sc(40)
                    height: width
                    hoverEnabled: true
                    scale: clave.text !== "" ? 1 : 0.85
                    Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                    background: Rectangle {
                        radius: width / 2
                        color: clave.text !== "" ? root.rana : (enviarBtn.hovered ? Qt.rgba(0.93, 0.95, 0.99, 0.08) : "transparent")
                        opacity: enviarBtn.pressed ? 0.78 : 1
                        Behavior on color { ColorAnimation { duration: 180 } }
                    }
                    contentItem: Text {
                        text: "→"
                        color: clave.text !== "" ? root.fondo : root.texto2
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

        Item { width: 1; height: root.sc(16) }

        // Nombre del usuario bajo la contraseña (con flechas si hay más de uno).
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: root.sc(12)
            visible: !root.editandoUsuario

            Text {
                visible: userModel.count > 1
                anchors.verticalCenter: parent.verticalCenter
                text: "‹"
                color: anteriorArea.containsMouse ? root.rana : root.texto2
                font.family: "Inter"
                font.pixelSize: root.sc(24)
                MouseArea {
                    id: anteriorArea
                    anchors.fill: parent
                    anchors.margins: -root.sc(8)
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.elegirUsuario(root.indiceUsuario - 1)
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.nombreVisible || root.usuarioActual || "Usuario"
                color: root.texto
                font.family: "Inter"
                font.pixelSize: root.sc(18)
                font.weight: Font.DemiBold
            }

            Text {
                visible: userModel.count > 1
                anchors.verticalCenter: parent.verticalCenter
                text: "›"
                color: siguienteArea.containsMouse ? root.rana : root.texto2
                font.family: "Inter"
                font.pixelSize: root.sc(24)
                MouseArea {
                    id: siguienteArea
                    anchors.fill: parent
                    anchors.margins: -root.sc(8)
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.elegirUsuario(root.indiceUsuario + 1)
                }
            }
        }

        Item { width: 1; height: root.sc(6) }

        // Enlace discreto para escribir otro usuario.
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.editandoUsuario ? "Volver a la cuenta" : "Cambiar de usuario"
            color: cambioArea.containsMouse ? root.rana : root.apagado
            font.family: "Inter"
            font.pixelSize: root.sc(14)
            visible: userModel.count > 0
            MouseArea {
                id: cambioArea
                anchors.fill: parent
                anchors.margins: -root.sc(6)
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

        Item { width: 1; height: aviso.visible ? root.sc(10) : 0 }

        Text {
            id: aviso
            visible: text !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            color: root.rojo
            font.family: "Inter"
            font.pixelSize: root.sc(14)
            font.weight: Font.DemiBold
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
                color: Qt.rgba(0.14, 0.16, 0.23, 0.76)
                border.color: sesion.activeFocus || sesion.hovered ? root.rana : Qt.rgba(0.93, 0.95, 0.99, 0.10)
                border.width: 1
            }
        }
    }

    // Firma discreta abajo, como en la pantalla de bloqueo.
    Row {
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottomMargin: 30
        spacing: 8
        opacity: root.listo ? 0.7 : 0
        Behavior on opacity { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }

        Image {
            anchors.verticalCenter: parent.verticalCenter
            width: 20
            height: 20
            source: "avatar.png"
            sourceSize: Qt.size(40, 40)
            fillMode: Image.PreserveAspectFit
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "RanitaxOS"
            color: root.texto
            font.family: "Inter"
            font.pixelSize: 14
            font.weight: Font.DemiBold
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
                    color: Qt.rgba(0.14, 0.16, 0.23, 0.76)
                    border.color: boton.hovered ? root.rana : Qt.rgba(0.93, 0.95, 0.99, 0.10)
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
