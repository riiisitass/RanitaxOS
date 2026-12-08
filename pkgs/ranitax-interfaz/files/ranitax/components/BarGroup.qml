import QtQuick
import QtQuick.Layouts
import qs.services

// Píldora continua de la barra superior: un solo «nenúfar» que agrupa varios tramos
// (BarSegment) separados por líneas finas (BarDivider). Flotante lleva cristal o vidrio
// con borde; pegada se funde con la franja de la barra.
Card {
    id: grp

    property bool floating: true
    default property alias content: row.data

    radius: Theme.barRadius
    glassOn: Atomic.on && floating
    glassDim: Theme.glassClarity
    color: floating ? Theme.alpha(Theme.panelBase, Theme.glassOpacity("bar")) : "transparent"
    border.width: floating && !glassOn ? 1 : 0
    border.color: Theme.alpha(Theme.fg, 0.10)
    implicitHeight: Theme.barPillHeight
    implicitWidth: row.implicitWidth + 4

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 0
    }
}
