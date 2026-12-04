import QtQuick
import qs.services

// Línea superior sutil de un único acento para tarjetas y barras flotantes.
Rectangle {
    id: root
    property color accent: Theme.primary

    anchors.top: parent.top
    anchors.horizontalCenter: parent.horizontalCenter
    width: parent.width - 2 * (parent.radius ?? 0)
    height: 1
    opacity: 0.48
    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: "transparent" }
        GradientStop { position: 0.25; color: root.accent }
        GradientStop { position: 0.75; color: root.accent }
        GradientStop { position: 1; color: "transparent" }
    }
}
