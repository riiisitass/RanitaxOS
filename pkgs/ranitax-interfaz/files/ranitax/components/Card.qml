import QtQuick
import qs.services

// Fondo translúcido de los paneles del shell. Con el shell Atomic, es de Cristal Cuántico.
Rectangle {
    id: card
    // cristal: por defecto con Atomic; las píldoras de la barra lo piden solo cuando flotan
    property bool glassOn: Atomic.on
    // cuánto oscurece el cristal el fondo (1 = nada); la barra superior lo usa más claro
    property real glassDim: 0.72
    // capa de estado (hover, abierto) por ENCIMA del cristal: el color del Rectangle queda debajo y no se ve
    property color stateColor: "transparent"

    radius: Theme.radiusLarge
    color: Theme.alpha(Theme.panelBase, Theme.glassOpacity("panels"))
    border.width: Atomic.on ? 0 : 1
    border.color: Theme.alpha(Theme.fg, 0.08)
    Loader {
        anchors.fill: parent
        active: card.glassOn       // primer hijo: queda encima del color y debajo del contenido
        sourceComponent: Glass { radius: card.radius; dim: card.glassDim }
    }
    Rectangle {
        anchors.fill: parent
        visible: card.glassOn
        radius: card.radius
        color: card.stateColor
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
    }
    GlassRim { anchors.fill: parent; visible: card.glassOn; radius: card.radius }
}
