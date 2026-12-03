// RanitaxOS: centro de control (Super+I, clic en los íconos de estado o en la hora). Junta lo mejor de
// GNOME, Windows 11 y Android: ajustes rápidos, volumen y brillo, Wi-Fi sin salir del panel, la música
// que suena, el historial de notificaciones y accesos a la configuración avanzada.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Mpris
import Quickshell.Networking

Capa {
    id: centro
    nombre: "centro"
    atenuado: 0.12

    property string vista: "inicio"   // inicio | wifi
    readonly property var reproductor: Mpris.players.values.length > 0 ? (Mpris.players.values.find(p => p.isPlaying) || Mpris.players.values[0]) : null

    onAbiertaChanged: {
        if (abierta) {
            vista = "inicio";
            Sistema.refrescar();
        }
        Sistema.buscarRedes(abierta && vista === "wifi");
    }
    onVistaChanged: Sistema.buscarRedes(abierta && vista === "wifi")

    Tarjeta {
        id: tarjeta
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: 60
        anchors.rightMargin: 10
        width: 440
        height: Math.min(columna.implicitHeight + 36, centro.height - 140)
        opacity: centro.progreso
        transform: Translate { y: -16 * (1 - centro.progreso) }
        radius: 26
        clip: true

        Behavior on height { NumberAnimation { duration: Tema.anim; easing.type: Easing.OutCubic } }

        ColumnLayout {
            id: columna
            anchors.fill: parent
            anchors.margins: 18
            spacing: 14

            // ---- Encabezado ----
            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                Rectangle {
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 44
                    radius: 22
                    color: Tema.superficie
                    Image {
                        anchors.centerIn: parent
                        width: 30
                        height: 30
                        source: "file:///usr/share/pixmaps/ranitax-logo.png"
                        sourceSize: Qt.size(64, 64)
                        mipmap: true
                    }
                }
                ColumnLayout {
                    spacing: 0
                    Texto { text: Estado.usuario || "RanitaxOS"; tam: 15; font.weight: Font.DemiBold; color: Tema.blanco }
                    Texto { text: Sistema.encendido ? "Encendido hace " + Sistema.encendido : "RanitaxOS"; tam: 11; color: Tema.tenue }
                }
                Item { Layout.fillWidth: true }
                BotonIcono {
                    icono: "󰸉"
                    onClic: Estado.alternar("fondos")
                }
                BotonIcono {
                    icono: "󰌾"
                    onClic: {
                        Estado.cerrarTodo();
                        Estado.ejecutar("loginctl lock-session");
                    }
                }
                BotonIcono {
                    icono: "󰐥"
                    colorIcono: encima ? Tema.rojo : Tema.texto
                    onClic: Estado.alternar("energia")
                }
            }

            // ---- Ajustes rápidos ----
            GridLayout {
                Layout.fillWidth: true
                columns: 2
                rowSpacing: 10
                columnSpacing: 10

                Interruptor {
                    Layout.fillWidth: true
                    icono: Sistema.iconoRed
                    titulo: Sistema.cable ? "Red" : "Wi-Fi"
                    detalle: Sistema.nombreRed
                    encendido: Sistema.wifiEncendido || Sistema.cable
                    conMas: Sistema.wifi !== null
                    onAlternar: Sistema.alternarWifi()
                    onMas: centro.vista = "wifi"
                }
                Interruptor {
                    Layout.fillWidth: true
                    icono: Sistema.iconoBt
                    titulo: "Bluetooth"
                    detalle: Sistema.nombreBt
                    encendido: Sistema.btEncendido
                    conMas: true
                    onAlternar: Sistema.alternarBt()
                    onMas: {
                        Estado.cerrarTodo();
                        Estado.ejecutar("ranitax-bluetooth");
                    }
                }
                Interruptor {
                    Layout.fillWidth: true
                    icono: Notifs.noMolestar ? "󰂛" : "󰂚"
                    titulo: "No molestar"
                    detalle: Notifs.noMolestar ? "Avisos en silencio" : "Desactivado"
                    encendido: Notifs.noMolestar
                    onAlternar: Notifs.noMolestar = !Notifs.noMolestar
                }
                Interruptor {
                    Layout.fillWidth: true
                    icono: Sistema.luzNocturna ? "󰖔" : "󰖨"
                    titulo: "Luz nocturna"
                    detalle: Sistema.luzNocturna ? "Tonos cálidos" : "Desactivada"
                    encendido: Sistema.luzNocturna
                    onAlternar: Sistema.alternarLuzNocturna()
                }
                Interruptor {
                    Layout.fillWidth: true
                    visible: Sistema.perfil !== ""
                    icono: "󰈐"
                    titulo: "Ventilador"
                    detalle: Sistema.perfil.replace(/^\S+\s*/, "")
                    encendido: Sistema.perfil.indexOf("turbo") >= 0
                    onAlternar: Sistema.siguientePerfil()
                }
                Interruptor {
                    Layout.fillWidth: true
                    icono: "󰹑"
                    titulo: "Captura"
                    detalle: "Elegir una zona"
                    onAlternar: {
                        Estado.cerrarTodo();
                        Estado.ejecutar("sleep 0.5; ranitax-screenshot zona");
                    }
                }
            }

            // ---- Volumen y brillo ----
            Deslizador {
                Layout.fillWidth: true
                icono: Sistema.iconoVolumen
                valor: Sistema.silencio ? 0 : Sistema.volumen
                onCambiado: v => Sistema.fijarVolumen(v)
                onClicIcono: Sistema.alternarSilencio()
            }
            Deslizador {
                Layout.fillWidth: true
                visible: Sistema.brillo >= 0
                icono: "󰃠"
                valor: Sistema.brillo
                onCambiado: v => Sistema.fijarBrillo(v)
            }

            // ---- Música ----
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 84
                visible: centro.reproductor !== null && centro.vista === "inicio"
                radius: Tema.radioMedio
                color: Tema.superficie

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 12
                    ClippingRectangle {
                        Layout.preferredWidth: 60
                        Layout.preferredHeight: 60
                        radius: 12
                        color: Tema.superficie2
                        Image {
                            anchors.fill: parent
                            source: centro.reproductor ? centro.reproductor.trackArtUrl : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                        Icono {
                            anchors.centerIn: parent
                            visible: !centro.reproductor || !centro.reproductor.trackArtUrl
                            text: "󰝚"
                            tam: 24
                            color: Tema.verde
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Texto { Layout.fillWidth: true; text: centro.reproductor ? centro.reproductor.trackTitle || "Sin título" : ""; font.weight: Font.DemiBold; color: Tema.blanco }
                        Texto { Layout.fillWidth: true; text: centro.reproductor ? centro.reproductor.trackArtist || centro.reproductor.identity : ""; tam: 12; color: Tema.texto2 }
                    }
                    BotonIcono { icono: "󰒮"; onClic: centro.reproductor.previous() }
                    BotonIcono {
                        icono: centro.reproductor && centro.reproductor.isPlaying ? "󰏤" : "󰐊"
                        activo: true
                        onClic: centro.reproductor.togglePlaying()
                    }
                    BotonIcono { icono: "󰒭"; onClic: centro.reproductor.next() }
                }
            }

            // ---- Redes Wi-Fi ----
            ColumnLayout {
                Layout.fillWidth: true
                visible: centro.vista === "wifi"
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    BotonIcono { icono: "󰁍"; onClic: centro.vista = "inicio" }
                    Texto { text: "Redes Wi-Fi"; tam: 15; font.weight: Font.DemiBold; color: Tema.blanco; Layout.fillWidth: true }
                    BotonIcono {
                        icono: "󰒓"
                        onClic: {
                            Estado.cerrarTodo();
                            Estado.ejecutar("nm-connection-editor");
                        }
                    }
                }

                ListView {
                    id: redes
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(contentHeight, 320)
                    clip: true
                    spacing: 6
                    model: Sistema.redesWifi.slice().sort((a, b) => (b.connected - a.connected) || (b.signalStrength - a.signalStrength))
                    property string pidiendo: ""

                    delegate: Rectangle {
                        id: red
                        required property var modelData
                        readonly property bool segura: modelData.security !== WifiSecurityType.None && modelData.security !== WifiSecurityType.Owe
                        width: redes.width
                        height: redes.pidiendo === modelData.name ? 96 : 48
                        radius: Tema.radioChico
                        color: modelData.connected ? Tema.alfa(Tema.verde, 0.18) : zonaRed.containsMouse ? Tema.superficie2 : Tema.superficie
                        Behavior on height { NumberAnimation { duration: Tema.anim } }

                        MouseArea {
                            id: zonaRed
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (red.modelData.connected)
                                    red.modelData.disconnect();
                                else if (red.modelData.known || !red.segura)
                                    red.modelData.connect();
                                else {
                                    redes.pidiendo = red.modelData.name;
                                    clave.forceActiveFocus();
                                }
                            }
                        }
                        RowLayout {
                            x: 14
                            y: 0
                            width: parent.width - 28
                            height: 48
                            spacing: 10
                            Icono { text: Sistema.iconoSenal(red.modelData.signalStrength); color: red.modelData.connected ? Tema.verde : Tema.texto }
                            Texto { Layout.fillWidth: true; text: red.modelData.name; color: Tema.blanco }
                            Texto { visible: red.modelData.connected; text: "Conectada"; tam: 11; color: Tema.verde }
                            Texto { visible: red.modelData.stateChanging; text: "…"; color: Tema.texto2 }
                            Icono { visible: red.segura; text: "󰌾"; tam: 13; color: Tema.tenue }
                        }
                        Rectangle {
                            visible: redes.pidiendo === red.modelData.name
                            x: 14
                            y: 52
                            width: parent.width - 28
                            height: 36
                            radius: 18
                            color: Tema.fondo
                            TextInput {
                                id: clave
                                anchors.fill: parent
                                anchors.leftMargin: 16
                                anchors.rightMargin: 16
                                verticalAlignment: TextInput.AlignVCenter
                                echoMode: TextInput.Password
                                font.family: Tema.fuente
                                font.pixelSize: 13
                                color: Tema.blanco
                                onAccepted: {
                                    red.modelData.connectWithPsk(text);
                                    text = "";
                                    redes.pidiendo = "";
                                }
                                Texto {
                                    visible: !clave.text
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Contraseña y Enter"
                                    color: Tema.tenue
                                    tam: 12
                                }
                            }
                        }
                    }

                    Texto {
                        anchors.centerIn: parent
                        visible: redes.count === 0
                        text: Sistema.wifiEncendido ? "Buscando redes…" : "El Wi-Fi está apagado"
                        color: Tema.tenue
                    }
                }
            }

            // ---- Notificaciones ----
            RowLayout {
                Layout.fillWidth: true
                visible: centro.vista === "inicio"
                Texto { text: "Notificaciones"; tam: 15; font.weight: Font.DemiBold; color: Tema.blanco; Layout.fillWidth: true }
                Rectangle {
                    visible: Notifs.cantidad > 0
                    implicitWidth: textoBorrar.implicitWidth + 22
                    implicitHeight: 28
                    radius: 14
                    color: zonaBorrar.containsMouse ? Tema.superficie2 : Tema.superficie
                    Texto { id: textoBorrar; anchors.centerIn: parent; text: "Borrar todo"; tam: 12 }
                    MouseArea { id: zonaBorrar; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Notifs.borrarTodo() }
                }
            }
            ListView {
                id: lista
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: Notifs.cantidad > 0 ? Math.min(contentHeight, 120) : 90
                Layout.preferredHeight: Notifs.cantidad > 0 ? contentHeight : 90
                visible: centro.vista === "inicio"
                clip: true
                spacing: 8
                model: Notifs.historial.slice().reverse()
                delegate: Aviso {
                    required property var modelData
                    notif: modelData
                    width: lista.width
                    onCerrada: modelData.dismiss()
                }
                add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Tema.anim } }
                displaced: Transition { NumberAnimation { property: "y"; duration: Tema.anim; easing.type: Easing.OutCubic } }

                Column {
                    anchors.centerIn: parent
                    visible: Notifs.cantidad === 0
                    spacing: 4
                    Texto { anchors.horizontalCenter: parent.horizontalCenter; text: "🐸"; tam: 28 }
                    Texto { anchors.horizontalCenter: parent.horizontalCenter; text: "Todo tranquilo en la charca"; color: Tema.tenue }
                }
            }

            // ---- Configuración avanzada ----
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: Tema.borde
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 2

                Repeater {
                    model: [
                        { i: "󰍹", t: "Pantallas", c: "nwg-displays" },
                        { i: "󰕾", t: "Sonido", c: "pavucontrol" },
                        { i: "󰏖", t: "Tienda", c: "gnome-software" },
                        { i: "󰚰", t: "Actualizar", c: "" },
                        { i: "󰁯", t: "Restaurar", c: "btrfs-assistant" },
                        { i: "󰋊", t: "Discos", c: "gnome-disks" },
                        { i: "󰒓", t: "Diagnóstico", c: "" }
                    ]

                    Item {
                        id: acceso
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 58

                        Rectangle {
                            anchors.fill: parent
                            radius: Tema.radioChico
                            color: zonaAcceso.containsMouse ? Tema.superficie : "transparent"
                            Behavior on color { ColorAnimation { duration: Tema.anim } }
                        }
                        Column {
                            anchors.centerIn: parent
                            spacing: 4
                            Icono { anchors.horizontalCenter: parent.horizontalCenter; text: acceso.modelData.i; tam: 19; color: Tema.verde }
                            Texto { anchors.horizontalCenter: parent.horizontalCenter; text: acceso.modelData.t; tam: 10; color: Tema.texto2 }
                        }
                        Rectangle {
                            visible: acceso.modelData.t === "Actualizar" && Sistema.actualizaciones > 0
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: 4
                            width: Math.max(18, numero.implicitWidth + 8)
                            height: 18
                            radius: 9
                            color: Tema.ambar
                            Texto { id: numero; anchors.centerIn: parent; text: Sistema.actualizaciones; tam: 10; color: Tema.fondo; font.weight: Font.Bold }
                        }
                        MouseArea {
                            id: zonaAcceso
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Estado.cerrarTodo();
                                if (acceso.modelData.t === "Actualizar")
                                    Estado.terminal("Actualizar RanitaxOS", "ribbit update");
                                else if (acceso.modelData.t === "Diagnóstico")
                                    Estado.terminal("ribbit doctor", "ribbit doctor");
                                else
                                    Estado.ejecutar(acceso.modelData.c);
                            }
                        }
                    }
                }
            }
        }
    }
}
