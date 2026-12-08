import QtQuick
import qs.services

// Botones de ventana (cerrar, minimizar, maximizar) para las ventanas propias del shell, al estilo macOS:
// tres círculos de color que muestran su símbolo al pasar el mouse. El orden sigue «Botones a la izquierda»
// de Personalizar → Ventanas (izquierda: cerrar primero; derecha: cerrar al final).
//   WindowControls { title: "Personalizar"; onClose: Shell.personalizeOpen = false }
Row {
    id: root
    required property string title       // título de la ventana (para encontrarla en Hyprland)
    signal close()

    readonly property var win: Wm.shellWindow(title)
    readonly property bool leftSide: Settings.windows.buttonsLeft
    readonly property var order: leftSide ? ["close", "min", "max"] : ["min", "max", "close"]

    spacing: 9
    layoutDirection: Qt.LeftToRight

    HoverHandler { id: hover }

    Repeater {
        model: root.order
        Rectangle {
            id: b
            required property string modelData
            readonly property var spec: ({
                close: { c: Theme.winClose, g: "close", t: "Cerrar" },
                min: { c: Theme.winMin, g: "remove", t: "Minimizar" },
                max: { c: Theme.winMax, g: root.win?.maximized ? "close_fullscreen" : "open_in_full", t: "Maximizar" }
            })[modelData]
            width: 15; height: 15; radius: 7.5
            color: area.pressed ? Qt.darker(spec.c, 1.25) : spec.c
            border.width: 1; border.color: Qt.darker(spec.c, 1.35)
            opacity: root.win && !root.win.activated && !hover.hovered ? 0.55 : 1
            Behavior on opacity { NumberAnimation { duration: 140 } }
            Icon {
                anchors.centerIn: parent
                text: b.spec.g
                size: 11
                color: Qt.rgba(0, 0, 0, 0.6)
                opacity: hover.hovered ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 120 } }
            }
            MouseArea {
                id: area
                anchors.fill: parent
                anchors.margins: -4                       // más fácil de acertar que el círculo
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (b.modelData === "close") root.close();
                    else if (b.modelData === "min") Wm.minimize(root.win);
                    else Wm.toggleMax(root.win);
                }
            }
        }
    }
}
