import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// Menú de clic derecho reutilizable del shell. Se coloca sobre su padre (anchors.fill) y se
// abre con openAt(x, y, items). Cada item: { label, icon?, action, danger?, separator? }.
// Emite triggered(action) al elegir. Respeta Theme.*, easeOpen/springBezier y RAM 0 (cerrado
// no dibuja nada ni corre Timers; el modelo se vacía al cerrar).
Item {
    id: root

    // Lista de opciones; cada una es un objeto. Un {separator:true} dibuja una línea divisoria.
    property var items: []
    property bool opened: false
    // Posición pedida (esquina superior izquierda del menú), ya clamp-eada dentro del padre.
    property real px: 0
    property real py: 0
    readonly property int menuWidth: 220

    signal triggered(string action)

    anchors.fill: parent
    visible: opened
    z: 10000

    function openAt(x: real, y: real, model: var): void {
        items = model || [];
        // No dejar que el menú se salga del padre.
        const w = menuWidth;
        const h = card.implicitHeight > 0 ? card.implicitHeight : 240;
        px = Math.max(8, Math.min(x, width - w - 8));
        py = Math.max(8, Math.min(y, height - h - 8));
        opened = true;
        root.forceActiveFocus();
    }

    function close(): void {
        opened = false;
        items = [];
    }

    // Capa que captura el clic fuera para cerrar (y evita que llegue a lo de abajo).
    MouseArea {
        anchors.fill: parent
        enabled: root.opened
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: root.close()
    }

    Keys.onEscapePressed: root.close()

    Card {
        id: card
        x: root.px
        y: root.py
        width: root.menuWidth
        implicitHeight: col.implicitHeight + 12
        height: implicitHeight
        glassOn: true
        radius: Theme.radius
        opacity: root.opened ? 1 : 0
        scale: root.opened ? 1 : 0.92
        transformOrigin: Item.TopLeft

        Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
        Behavior on scale {
            NumberAnimation {
                duration: Theme.anim
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.springBezier
            }
        }

        ColumnLayout {
            id: col
            anchors.fill: parent
            anchors.margins: 6
            spacing: 0

            Repeater {
                model: root.items
                delegate: Loader {
                    required property var modelData
                    Layout.fillWidth: true
                    sourceComponent: modelData.separator ? sepComp : itemComp

                    Component {
                        id: sepComp
                        Item {
                            implicitHeight: 9
                            Rectangle {
                                anchors.centerIn: parent
                                width: parent.width - 12
                                height: 1
                                color: Theme.alpha(Theme.fg, 0.10)
                            }
                        }
                    }

                    Component {
                        id: itemComp
                        Rectangle {
                            implicitHeight: 36
                            radius: Theme.radiusSmall
                            readonly property bool danger: modelData.danger === true
                            color: area.containsMouse
                                   ? (danger ? Theme.alpha(Theme.error, 0.18) : Theme.alpha(Theme.fg, 0.10))
                                   : "transparent"
                            Behavior on color { ColorAnimation { duration: Theme.animFast } }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 10
                                Icon {
                                    visible: (modelData.icon ?? "") !== ""
                                    text: modelData.icon ?? ""
                                    size: 18
                                    color: danger ? Theme.error : Theme.fg
                                }
                                Txt {
                                    Layout.fillWidth: true
                                    text: modelData.label ?? ""
                                    color: danger ? Theme.error : Theme.fg
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }

                            MouseArea {
                                id: area
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const a = modelData.action ?? "";
                                    root.close();
                                    if (a !== "") root.triggered(a);
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
