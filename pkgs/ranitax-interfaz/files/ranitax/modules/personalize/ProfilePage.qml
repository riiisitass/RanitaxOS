import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// Perfil: para qué usas tu PC (Trabajo y estudio · Gaming · Completo). Es lo mismo que se elige en la bienvenida:
// cambia el estilo y los extras de una vez, e instala las apps que falten.
// Idea tomada de Quantum Linux 2.0 (GPL-3.0-or-later, ver CREDITOS.md).
ColumnLayout {
    id: page
    spacing: 24
    property string confirm: ""              // perfil que se está por aplicar (pide confirmación)

    Group {
        title: "¿Para qué usas tu PC?"
        help: "Un perfil deja todo listo de una vez: el escritorio, el rendimiento y las apps. Después puedes ajustar cada detalle en las otras secciones."
        Repeater {
            model: Profiles.list
            Rectangle {
                id: card
                required property var modelData
                readonly property bool on: Profiles.current === modelData.id
                Layout.fillWidth: true
                implicitHeight: cl.implicitHeight + 32
                radius: Theme.radiusLarge
                color: on ? Theme.alpha(Theme.primary, 0.1) : Theme.surfaceHigh
                border.width: on ? 2 : 1
                border.color: on ? Theme.primary : Theme.alpha(Theme.fg, 0.06)
                RowLayout {
                    id: cl
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                    anchors.margins: 16
                    spacing: 16
                    Rectangle {
                        Layout.alignment: Qt.AlignTop
                        implicitWidth: 52; implicitHeight: 52; radius: 16
                        color: card.on ? Theme.primary : Theme.alpha(Theme.primary, 0.12)
                        Icon { anchors.centerIn: parent; text: card.modelData.icon; size: 28; fill: card.on ? 1 : 0; color: card.on ? Theme.primaryFg : Theme.primary }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Txt {
                                Layout.maximumWidth: implicitWidth
                                Layout.fillWidth: true
                                text: card.modelData.name
                                font.weight: Font.Bold; font.pixelSize: Theme.textNormal + 3
                                elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
                            }
                            Rectangle {
                                implicitWidth: tg.implicitWidth + 20; implicitHeight: 24; radius: 12
                                color: card.on ? Theme.primary : Theme.alpha(Theme.fg, 0.08)
                                Txt {
                                    id: tg
                                    anchors.centerIn: parent
                                    text: card.on ? "Tu perfil" : card.modelData.tag
                                    font.pixelSize: Theme.textSmall; font.weight: Font.DemiBold
                                    color: card.on ? Theme.primaryFg : Theme.fgMuted
                                    elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
                                }
                            }
                            Item { Layout.fillWidth: true }
                        }
                        Txt {
                            Layout.fillWidth: true
                            text: card.modelData.desc
                            color: Theme.fgMuted
                            wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                        }
                        Flow {
                            id: itemsFlow
                            Layout.fillWidth: true; Layout.topMargin: 4
                            spacing: 8
                            Repeater {
                                model: card.modelData.items
                                Row {
                                    required property var modelData
                                    spacing: 4
                                    rightPadding: 12
                                    Icon { text: "check_circle"; size: 16; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                                    Txt {
                                        width: Math.min(implicitWidth, Math.max(80, itemsFlow.width - 36))
                                        text: modelData
                                        font.pixelSize: Theme.textSmall + 1
                                        anchors.verticalCenter: parent.verticalCenter
                                        verticalAlignment: Text.AlignVCenter
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }
                        // confirmación: cambia el estilo del escritorio
                        RowLayout {
                            visible: page.confirm === card.modelData.id
                            Layout.fillWidth: true
                            Layout.topMargin: 8
                            spacing: 8
                            Icon { text: "info"; size: 18; color: Theme.primary }
                            Txt {
                                Layout.fillWidth: true
                                text: Shell.live ? "Se cambiará el estilo del escritorio. Las apps se instalan después de instalar RanitaxOS."
                                                 : "Se cambiará el estilo del escritorio y se instalarán las apps que falten."
                                color: Theme.fgMuted
                                wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight
                            }
                            PillButton { text: "Cancelar"; onClicked: page.confirm = "" }
                            PillButton { text: "Aplicar"; icon: "check"; strong: true; onClicked: { Profiles.apply(card.modelData.id); page.confirm = ""; } }
                        }
                    }
                    PillButton {
                        Layout.alignment: Qt.AlignTop
                        visible: page.confirm !== card.modelData.id
                        text: card.on ? "Volver a aplicar" : "Usar este perfil"
                        icon: card.on ? "refresh" : "arrow_forward"
                        strong: !card.on
                        onClicked: page.confirm = card.modelData.id
                    }
                }
            }
        }
    }

    Txt {
        Layout.fillWidth: true
        text: "Perfil = para qué usas tu PC. Modo = lo que haces ahora (relajación, concentración, noche). Estilo = cómo se ve."
        color: Theme.fgMuted; font.pixelSize: Theme.textSmall
        wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
    }
}
