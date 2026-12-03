// Deslizador grueso con ícono dentro (volumen, brillo). Clic o arrastre para fijar; rueda para ajustar.
import QtQuick

Item {
    id: d

    property real valor: 0
    property string icono
    signal cambiado(real v)
    signal clicIcono

    implicitHeight: 44

    Rectangle {
        id: pista
        anchors.fill: parent
        radius: height / 2
        color: Tema.superficie

        Rectangle {
            width: Math.max(pista.height, pista.width * Math.max(0, Math.min(1, d.valor)))
            height: parent.height
            radius: height / 2
            color: Tema.verde
            Behavior on width { enabled: !arrastre.pressed; NumberAnimation { duration: Tema.anim; easing.type: Easing.OutCubic } }
        }
    }

    MouseArea {
        id: arrastre
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        function fijar(x) {
            d.cambiado(Math.max(0, Math.min(1, x / width)));
        }
        onPressed: m => fijar(m.x)
        onPositionChanged: m => {
            if (pressed)
                fijar(m.x);
        }
        onWheel: w => d.cambiado(Math.max(0, Math.min(1, d.valor + (w.angleDelta.y > 0 ? 0.05 : -0.05))))
    }

    Item {
        width: pista.height
        height: pista.height
        Icono {
            anchors.centerIn: parent
            text: d.icono
            tam: 18
            color: Tema.fondo
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: d.clicIcono()
        }
    }

    Texto {
        anchors.right: parent.right
        anchors.rightMargin: 16
        anchors.verticalCenter: parent.verticalCenter
        text: Math.round(d.valor * 100) + "%"
        tam: 12
        color: d.valor > 0.88 ? Tema.fondo : Tema.texto2
    }
}
