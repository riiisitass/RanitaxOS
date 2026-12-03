// RanitaxOS: barra superior en tres islas flotantes.
//   izquierda: rana (abre el lanzador) y escritorios · centro: hora y fecha · derecha: bandeja, estado,
//   notificaciones y apagado. En el USB en vivo aparece además "Instalar RanitaxOS".
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import Quickshell.Widgets

PanelWindow {
    id: barra

    property var pantalla
    readonly property var monitor: Hyprland.monitorFor(pantalla)

    screen: pantalla
    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: 56
    exclusiveZone: 52
    color: "transparent"
    WlrLayershell.namespace: "ranitax-barra"

    SystemClock {
        id: reloj
        precision: SystemClock.Minutes
    }

    // ---------- Izquierda ----------
    Isla {
        anchors.left: parent.left
        anchors.leftMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 2
        espacio: 6

        Rectangle {
            implicitWidth: 34
            implicitHeight: 34
            radius: 17
            color: Estado.lanzador ? Tema.verde : zonaRana.containsMouse ? Tema.resalte : "transparent"
            Behavior on color { ColorAnimation { duration: Tema.anim } }

            Image {
                anchors.centerIn: parent
                width: 24
                height: 24
                source: "file:///usr/share/pixmaps/ranitax-logo.png"
                sourceSize: Qt.size(64, 64)
                mipmap: true
                rotation: zonaRana.containsMouse ? -8 : 0
                Behavior on rotation { NumberAnimation { duration: Tema.animLarga; easing.type: Easing.OutBack } }
            }
            MouseArea {
                id: zonaRana
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Estado.alternar("lanzador")
            }
        }

        Espacios {
            monitor: barra.monitor
            Layout.rightMargin: 8
        }
    }

    // ---------- Centro ----------
    Isla {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 2
        relleno: 18
        espacio: 10

        Texto {
            text: Qt.formatDateTime(reloj.date, "HH:mm")
            tam: 15
            font.weight: Font.DemiBold
            color: Tema.blanco
        }
        Rectangle {
            visible: Estado.enVivo || barra.width >= 1500
            implicitWidth: 4
            implicitHeight: 4
            radius: 2
            color: Tema.verde
        }
        Texto {
            // Pantallas chicas: fecha corta
            visible: !Estado.enVivo && barra.width < 1500
            text: reloj.date.toLocaleString(Qt.locale("es_CL"), "ddd d MMM")
            color: Tema.texto2
        }
        // Botón de instalar (solo en el USB en vivo)
        Rectangle {
            visible: Estado.enVivo
            implicitWidth: filaInstalar.implicitWidth + (barra.width >= 1100 ? 24 : 18)
            implicitHeight: 32
            radius: 16
            color: zonaInstalar.containsMouse ? Tema.verdeClaro : Tema.verde
            Behavior on color { ColorAnimation { duration: Tema.anim } }

            Row {
                id: filaInstalar
                anchors.centerIn: parent
                spacing: 6
                Icono { text: "󰋊"; color: Tema.fondo; tam: 15 }
                // En pantallas angostas (o con escala grande) queda solo el ícono.
                Texto { visible: barra.width >= 1100; text: "Instalar RanitaxOS"; color: Tema.fondo; font.weight: Font.DemiBold }
            }
            MouseArea {
                id: zonaInstalar
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Estado.ejecutar("ranitax-install")
            }
        }

        Texto {
            visible: !Estado.enVivo && barra.width >= 1500
            text: {
                const t = reloj.date.toLocaleString(Qt.locale("es_CL"), "dddd d 'de' MMMM");
                return t.charAt(0).toUpperCase() + t.slice(1);
            }
            color: Tema.texto2
        }
    }
    MouseArea {
        // Clic en la hora: centro de control (notificaciones), como en GNOME.
        z: -1
        x: barra.width / 2 - 140
        width: 280
        height: parent.height
        cursorShape: Qt.PointingHandCursor
        onClicked: Estado.alternar("centro")
    }

    // ---------- Derecha ----------
    Isla {
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 2
        espacio: 4

        // Bandeja del sistema
        Repeater {
            model: SystemTray.items

            Rectangle {
                id: elem
                required property var modelData
                implicitWidth: 30
                implicitHeight: 30
                radius: 15
                color: zonaBandeja.containsMouse ? Tema.resalte : "transparent"

                IconImage {
                    anchors.centerIn: parent
                    implicitSize: 18
                    source: elem.modelData.icon
                }
                MouseArea {
                    id: zonaBandeja
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    onClicked: m => {
                        if (m.button === Qt.MiddleButton)
                            elem.modelData.secondaryActivate();
                        else if (m.button === Qt.RightButton || elem.modelData.onlyMenu) {
                            const p = elem.mapToItem(null, 0, elem.height + 6);
                            elem.modelData.display(barra, p.x, p.y);
                        } else
                            elem.modelData.activate();
                    }
                }
            }
        }

        // Estado del equipo: un solo botón que abre el centro de control
        Rectangle {
            implicitWidth: filaEstado.implicitWidth + 22
            implicitHeight: 32
            radius: 16
            color: Estado.centro ? Tema.alfa(Tema.verde, 0.22) : zonaEstado.containsMouse ? Tema.resalte : "transparent"
            Behavior on color { ColorAnimation { duration: Tema.anim } }

            Row {
                id: filaEstado
                anchors.centerIn: parent
                spacing: 12

                Icono { text: Sistema.iconoRed; tam: 16 }
                Icono { text: Sistema.iconoBt; tam: 16; visible: Sistema.btEncendido }
                Icono { text: Sistema.iconoVolumen; tam: 16 }
                Row {
                    visible: Sistema.hayBateria
                    spacing: 4
                    Icono {
                        text: Sistema.iconoBateria
                        tam: 16
                        color: Sistema.cargando ? Tema.verde : Sistema.carga < 0.15 ? Tema.rojo : Tema.texto
                    }
                    Texto { text: Math.round(Sistema.carga * 100) + "%"; tam: 12 }
                }
            }
            MouseArea {
                id: zonaEstado
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Estado.alternar("centro")
                onWheel: w => Sistema.fijarVolumen(Sistema.volumen + (w.angleDelta.y > 0 ? 0.05 : -0.05))
            }
        }

        // Notificaciones (con globito si hay)
        Item {
            implicitWidth: 34
            implicitHeight: 34

            BotonIcono {
                anchors.fill: parent
                icono: Notifs.noMolestar ? "󰂛" : "󰂚"
                tam: 17
                onClic: Estado.alternar("centro")
                onClicDerecho: Notifs.noMolestar = !Notifs.noMolestar
            }
            Rectangle {
                visible: Notifs.cantidad > 0
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: 3
                width: 9
                height: 9
                radius: 5
                color: Tema.verde
                border.width: 2
                border.color: Tema.fondo
            }
        }

        BotonIcono {
            icono: "󰐥"
            tam: 17
            colorIcono: encima ? Tema.rojo : Tema.texto
            onClic: Estado.alternar("energia")
        }
    }
}
