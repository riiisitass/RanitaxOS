// RanitaxOS: barra lateral QML de Calamares (paleta oficial, sin Shapes ni Effects).
import QtQuick
import QtQuick.Layouts
import io.calamares.core
import io.calamares.ui

Item {
    id: root
    implicitWidth: 248
    implicitHeight: 640

    readonly property int stepCount: Math.max(1, stepList.count)
    readonly property int curIndex: Math.max(0, ViewManager.currentStepIndex)

    // Fondo oficial + divisor derecho
    Rectangle {
        anchors.fill: parent
        color: "#1a1b26"
    }
    Rectangle {
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        width: 1
        color: "#2f344d"
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        anchors.topMargin: 18
        anchors.bottomMargin: 14
        spacing: 12

        // Cabecera: medallón de la rana + nombre + versión
        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Rectangle {
                Layout.preferredWidth: 46
                Layout.preferredHeight: 46
                radius: 23
                color: "#24283b"
                border.width: 2
                border.color: "#84b98e"

                Image {
                    anchors.centerIn: parent
                    width: 30
                    height: 30
                    source: "file:///usr/share/pixmaps/ranitax-logo.png"
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3

                Text {
                    text: "RanitaxOS"
                    color: "#eef2ff"
                    font.pixelSize: 17
                    font.bold: true
                }
                Rectangle {
                    implicitWidth: verTxt.implicitWidth + 14
                    implicitHeight: 20
                    radius: 10
                    color: "#24283b"
                    border.width: 1
                    border.color: "#2f344d"

                    Text {
                        id: verTxt
                        anchors.centerIn: parent
                        text: "Versión 1.0"
                        color: "#84b98e"
                        font.pixelSize: 11
                        font.bold: true
                    }
                }
            }
        }

        // Progreso general
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "Paso " + Math.min(root.curIndex + 1, root.stepCount) + " de " + root.stepCount
                    color: "#a9b1d6"
                    font.pixelSize: 11
                    font.bold: true
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: Math.round((Math.min(root.curIndex + 1, root.stepCount) / root.stepCount) * 100) + " %"
                    color: "#84b98e"
                    font.pixelSize: 11
                    font.bold: true
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 5
                radius: 3
                color: "#2f344d"

                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: parent.width * Math.min(1, (root.curIndex + 1) / root.stepCount)
                    radius: 3
                    color: "#84b98e"
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: "#2f344d"
        }

        // Lista vertical de pasos desde ViewManager (altura adaptable para textos de hasta 2 líneas)
        ListView {
            id: stepList
            Layout.fillWidth: true
            Layout.fillHeight: true
            model: ViewManager
            spacing: 4
            clip: true
            interactive: contentHeight > height

            delegate: Item {
                id: rowItem
                required property int index
                required property string display

                readonly property bool active: index === root.curIndex
                readonly property bool done: index < root.curIndex
                readonly property bool last: index === stepList.count - 1

                width: stepList.width
                height: Math.max(44, labelTxt.implicitHeight + 18)

                // Línea conectora entre círculos (ajustada a la altura dinámica del ítem)
                Rectangle {
                    visible: !rowItem.last
                    x: 20
                    y: rowItem.height / 2 + 11
                    width: 2
                    height: Math.max(4, rowItem.height / 2 - 11 + stepList.spacing + 12)
                    color: rowItem.done ? "#3f6a4b" : "#2f344d"
                }

                // Tarjeta del paso
                Rectangle {
                    anchors.fill: parent
                    radius: 10
                    color: rowItem.active ? "#24283b" : "transparent"
                    border.width: rowItem.active ? 1 : 0
                    border.color: "#84b98e"

                    Rectangle {
                        visible: rowItem.active
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 3
                        width: 3
                        height: Math.min(22, parent.height - 14)
                        radius: 2
                        color: "#84b98e"
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 10

                        // Indicador circular numerado / completado
                        Rectangle {
                            Layout.preferredWidth: 22
                            Layout.preferredHeight: 22
                            Layout.alignment: Qt.AlignVCenter
                            radius: 11
                            color: rowItem.active ? "#84b98e"
                                 : rowItem.done ? "#3f6a4b"
                                 : "#24283b"
                            border.width: 1
                            border.color: rowItem.active || rowItem.done ? "#84b98e" : "#2f344d"

                            Text {
                                anchors.centerIn: parent
                                text: rowItem.done ? "✓" : String(rowItem.index + 1)
                                color: rowItem.active ? "#1a1b26"
                                     : rowItem.done ? "#eef2ff"
                                     : "#565f89"
                                font.pixelSize: 11
                                font.bold: true
                            }
                        }

                        Text {
                            id: labelTxt
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            text: rowItem.display
                            color: rowItem.active ? "#eef2ff"
                                 : rowItem.done ? "#b6dcbc"
                                 : "#a9b1d6"
                            font.pixelSize: 12
                            font.bold: rowItem.active
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            lineHeight: 1.15
                        }
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: "#2f344d"
        }

        Text {
            Layout.fillWidth: true
            text: "Asistente de instalación"
            color: "#565f89"
            font.pixelSize: 11
            horizontalAlignment: Text.AlignHCenter
        }
    }
}
