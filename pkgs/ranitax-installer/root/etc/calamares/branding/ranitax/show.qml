// RanitaxOS: diapositivas durante la instalación (paleta oficial).
import QtQuick 2.0
import calamares.slideshow 1.0

Presentation {
    id: presentation

    Timer {
        interval: 8000
        running: presentation.activatedInCalamares
        repeat: true
        onTriggered: presentation.goToNextSlide()
    }

    Rectangle { anchors.fill: parent; color: "#1a1b26"; z: -1 }

    Slide {
        Item {
            anchors.centerIn: parent
            width: parent.width * 0.84
            height: Math.min(280, parent.height * 0.88)

            Rectangle {
                id: ring
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                width: 176; height: 176; radius: 88
                color: "#24283b"
                border.width: 2
                border.color: "#84b98e"
                Image {
                    anchors.centerIn: parent
                    source: "file:///usr/share/pixmaps/ranitax-logo.png"
                    width: 124; height: 124
                    fillMode: Image.PreserveAspectFit
                }
            }
            Text {
                id: s1Title
                anchors.top: ring.bottom; anchors.topMargin: 22
                anchors.horizontalCenter: parent.horizontalCenter
                color: "#c0caf5"; font.pixelSize: 24; font.bold: true
                text: "Instalando RanitaxOS"
            }
            Text {
                anchors.top: s1Title.bottom; anchors.topMargin: 8
                anchors.horizontalCenter: parent.horizontalCenter
                color: "#a9b1d6"; font.pixelSize: 15
                text: "Un escritorio liviano, sobrio y listo para jugar."
            }
        }
    }

    Slide {
        Rectangle {
            anchors.centerIn: parent
            width: parent.width * 0.84; height: Math.min(220, Math.max(160, parent.height * 0.72)); radius: 18
            color: "#24283b"; border.width: 1; border.color: "#2f344d"
            Column {
                anchors.centerIn: parent; width: parent.width - 56; spacing: 12
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    color: "#84b98e"; font.pixelSize: 13; font.bold: true
                    text: "MANTENIMIENTO SIMPLE"
                }
                Text {
                    width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 4; elide: Text.ElideRight
                    lineHeight: 1.32; horizontalAlignment: Text.AlignHCenter
                    color: "#c0caf5"; font.pixelSize: 18
                    text: "<b>ribbit</b> reúne las tareas clave: <i>ribbit update</i> actualiza el sistema, " +
                          "<i>ribbit doctor</i> comprueba su estado y el panel <b>Salud del sistema</b> " +
                          "muestra todo sin abrir la terminal."
                }
            }
        }
    }

    Slide {
        Rectangle {
            anchors.centerIn: parent
            width: parent.width * 0.84; height: Math.min(220, Math.max(160, parent.height * 0.72)); radius: 18
            color: "#24283b"; border.width: 1; border.color: "#2f344d"
            Column {
                anchors.centerIn: parent; width: parent.width - 56; spacing: 12
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    color: "#84b98e"; font.pixelSize: 13; font.bold: true
                    text: "RECUPERACIÓN CON INSTANTÁNEAS"
                }
                Text {
                    width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 4; elide: Text.ElideRight
                    lineHeight: 1.32; horizontalAlignment: Text.AlignHCenter
                    color: "#c0caf5"; font.pixelSize: 18
                    text: "Antes de cada actualización se guarda una instantánea Btrfs con Snapper. " +
                          "Si algo falla, puedes restaurarla desde el menú de arranque o desde Personalizar."
                }
            }
        }
    }

    Slide {
        Rectangle {
            anchors.centerIn: parent
            width: parent.width * 0.84; height: Math.min(220, Math.max(160, parent.height * 0.72)); radius: 18
            color: "#24283b"; border.width: 1; border.color: "#2f344d"
            Column {
                anchors.centerIn: parent; width: parent.width - 56; spacing: 12
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    color: "#84b98e"; font.pixelSize: 13; font.bold: true
                    text: "LISTO PARA JUGAR Y AHORRAR BATERÍA"
                }
                Text {
                    width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 4; elide: Text.ElideRight
                    lineHeight: 1.32; horizontalAlignment: Text.AlignHCenter
                    color: "#c0caf5"; font.pixelSize: 18
                    text: "Steam, Heroic y Proton vienen preparados. Los juegos usan la gráfica dedicada " +
                          "y el escritorio mantiene bajo consumo en reposo y batería."
                }
            }
        }
    }

    // Indicadores de diapositiva
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 22
        spacing: 8
        Repeater {
            model: 4
            Rectangle {
                width: presentation.currentSlide === index ? 22 : 8
                height: 8; radius: 4
                color: presentation.currentSlide === index ? "#84b98e" : "#2f344d"
            }
        }
    }

    function onActivate() { presentation.currentSlide = 0 }
    function onLeave() { }
}
