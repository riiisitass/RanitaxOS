// RanitaxOS: diapositivas mientras se instala (colores de la paleta).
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
        Image {
            id: logo
            source: "file:///usr/share/pixmaps/ranitax-logo.png"
            width: 160; height: 160
            fillMode: Image.PreserveAspectFit
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -40
        }
        Text {
            anchors.top: logo.bottom; anchors.topMargin: 20
            anchors.horizontalCenter: parent.horizontalCenter
            color: "#c0caf5"; font.pixelSize: 22
            text: "Instalando RanitaxOS 🐸"
        }
    }
    Slide {
        Text {
            anchors.centerIn: parent; width: parent.width * 0.8
            color: "#c0caf5"; font.pixelSize: 18; wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            text: "<b style='color:#9ece6a'>ribbit</b> es tu ayudante: <i>ribbit update</i> actualiza todo, " +
                  "<i>ribbit doctor</i> revisa el sistema y <i>ribbit rollback</i> vuelve atrás si algo se rompe."
        }
    }
    Slide {
        Text {
            anchors.centerIn: parent; width: parent.width * 0.8
            color: "#c0caf5"; font.pixelSize: 18; wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            text: "Antes de cada actualización se guarda una instantánea. Si algo falla, elígela en el menú " +
                  "de arranque y ejecuta <i>ribbit rollback</i>."
        }
    }
    Slide {
        Text {
            anchors.centerIn: parent; width: parent.width * 0.8
            color: "#c0caf5"; font.pixelSize: 18; wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            text: "Steam, Heroic y Proton vienen listos. Los juegos usan la NVIDIA automáticamente " +
                  "y el resto del tiempo la gráfica integrada ahorra batería."
        }
    }

    function onActivate() { presentation.currentSlide = 0 }
    function onLeave() { }
}
