// Una notificación: ícono o imagen, app y hora, título, texto y botones de acción.
// Clic en el cuerpo: acción por defecto (si la hay). La X la descarta.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications

Rectangle {
    id: aviso

    required property var notif
    property bool emergente: false
    readonly property bool encima: zona.containsMouse || zonaX.containsMouse
    readonly property date llegada: new Date()

    signal cerrada

    implicitHeight: contenido.implicitHeight + 24
    radius: Tema.radioMedio
    color: emergente ? Tema.vidrioFuerte : (zona.containsMouse ? Tema.superficie2 : Tema.superficie)
    border.width: emergente || (notif && notif.urgency === NotificationUrgency.Critical) ? 1 : 0
    border.color: notif && notif.urgency === NotificationUrgency.Critical ? Tema.rojo : Tema.borde

    Behavior on color { ColorAnimation { duration: Tema.anim } }

    MouseArea {
        id: zona
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (!aviso.notif)
                return;
            const def = aviso.notif.actions.find(a => a.identifier === "default");
            if (def)
                def.invoke();
            aviso.cerrada();
        }
    }

    RowLayout {
        id: contenido
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 12
        spacing: 12

        Rectangle {
            Layout.alignment: Qt.AlignTop
            Layout.preferredWidth: 40
            Layout.preferredHeight: 40
            radius: 12
            color: Tema.superficie2

            readonly property string fuente: Notifs.icono(aviso.notif)

            IconImage {
                anchors.fill: parent
                anchors.margins: parent.fuente && aviso.notif && aviso.notif.image ? 0 : 6
                visible: parent.fuente !== ""
                source: parent.fuente
            }
            Icono {
                anchors.centerIn: parent
                visible: parent.fuente === ""
                text: "󰂚"
                tam: 18
                color: Tema.verde
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3

            RowLayout {
                Layout.fillWidth: true
                Texto {
                    Layout.fillWidth: true
                    text: (aviso.notif ? aviso.notif.appName || "Aviso" : "") + " · " + Qt.formatTime(aviso.llegada, "HH:mm")
                    tam: 11
                    color: Tema.tenue
                }
                Rectangle {
                    Layout.preferredWidth: 22
                    Layout.preferredHeight: 22
                    radius: 11
                    color: zonaX.containsMouse ? Tema.resalte : "transparent"
                    opacity: aviso.encima ? 1 : 0.0
                    Behavior on opacity { NumberAnimation { duration: Tema.anim } }
                    Icono { anchors.centerIn: parent; text: "󰅖"; tam: 13; color: Tema.texto2 }
                    MouseArea {
                        id: zonaX
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (aviso.notif)
                                aviso.notif.dismiss();
                        }
                    }
                }
            }
            Texto {
                Layout.fillWidth: true
                text: aviso.notif ? aviso.notif.summary : ""
                font.weight: Font.DemiBold
                color: Tema.blanco
                wrapMode: Text.Wrap
                maximumLineCount: 2
            }
            Texto {
                Layout.fillWidth: true
                visible: text !== ""
                text: aviso.notif ? aviso.notif.body : ""
                textFormat: Text.StyledText
                tam: 12
                color: Tema.texto2
                wrapMode: Text.Wrap
                maximumLineCount: aviso.emergente ? 4 : 3
                onLinkActivated: l => Qt.openUrlExternally(l)
            }
            Flow {
                Layout.fillWidth: true
                Layout.topMargin: 4
                spacing: 6
                visible: aviso.notif && aviso.notif.actions.filter(a => a.identifier !== "default").length > 0
                Repeater {
                    model: aviso.notif ? aviso.notif.actions.filter(a => a.identifier !== "default") : []
                    Rectangle {
                        required property var modelData
                        width: textoAccion.implicitWidth + 24
                        height: 30
                        radius: 15
                        color: zonaAccion.containsMouse ? Tema.verdeClaro : Tema.verde
                        Texto {
                            id: textoAccion
                            anchors.centerIn: parent
                            text: modelData.text
                            tam: 12
                            color: Tema.fondo
                            font.weight: Font.DemiBold
                        }
                        MouseArea {
                            id: zonaAccion
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                modelData.invoke();
                                aviso.cerrada();
                            }
                        }
                    }
                }
            }
        }
    }
}
