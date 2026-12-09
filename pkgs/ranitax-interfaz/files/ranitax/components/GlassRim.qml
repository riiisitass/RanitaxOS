import QtQuick
import qs.services

// Borde especular del cristal: contorno de 1 px y un brillo arriba que se apaga hacia los costados.
// Va encima del cristal y debajo del contenido (no recibe el mouse).
Item {
    id: rim
    property real radius: Theme.radiusLarge
    Rectangle {
        anchors.fill: parent
        radius: rim.radius
        color: "transparent"
        border.width: 1
        border.color: Theme.glassRim
        antialiasing: true
    }
    Rectangle {
        anchors.top: parent.top
        x: Math.min(rim.radius, parent.width / 4)
        width: parent.width - 2 * x
        height: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: 0.5; color: Theme.glassRimTop }
            GradientStop { position: 1; color: "transparent" }
        }
    }
}
