import QtQuick
import QtQuick.Layouts
import qs.services

// Tramo de una píldora de la barra (BarGroup). Al pasar el mouse se aclara con su tono;
// al pulsar el contenido se hunde y vuelve con el resorte de Theme.springBezier.
// El contenido (íconos y textos) se declara como hijos y define el ancho.
Item {
    id: seg

    // tono del resalte y del estado activo: Theme.fg (neutro), Theme.primary o Theme.error
    property color tone: Theme.fg
    property bool neutral: true          // resalte suave (neutro) o con color (tono de acento)
    property bool active: false          // abierto o encendido: resalte fijo
    property bool interactive: true      // sin clic: solo agrupa contenido (p. ej. la app activa)
    property bool wantsWheel: false
    property int padH: 10
    readonly property bool hovered: area.containsMouse
    readonly property bool pressed: area.pressed
    default property alias content: row.data

    signal clicked(var mouse)
    signal wheeled(var wheel)

    Layout.alignment: Qt.AlignVCenter
    implicitWidth: row.implicitWidth + 2 * padH
    implicitHeight: Theme.barPillHeight - 4

    Rectangle {
        anchors.fill: parent
        radius: Math.max(4, Theme.barRadius - 2)
        color: seg.active ? Theme.alpha(seg.tone, seg.neutral ? 0.12 : 0.20)
             : seg.hovered && seg.interactive ? Theme.alpha(seg.tone, seg.neutral ? 0.08 : 0.16)
             : "transparent"
        border.width: seg.active && !seg.neutral ? 1 : 0
        border.color: Theme.alpha(seg.tone, 0.45)
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        enabled: seg.interactive
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: seg.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: mouse => seg.clicked(mouse)
        onWheel: wheel => {
            if (seg.wantsWheel) seg.wheeled(wheel);
            else wheel.accepted = false;
        }
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 6
        scale: seg.pressed ? 0.92 : 1
        Behavior on scale {
            NumberAnimation {
                duration: Theme.anim
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.springBezier
            }
        }
    }
}
