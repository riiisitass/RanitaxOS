import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// Diálogo modal de confirmación unificado del shell. Reemplaza los "¿Seguro?" ad-hoc.
// Uso: se coloca sobre su padre (anchors.fill) y se abre con open(); emite accepted()/rejected().
// Respeta Theme.*, easeOpen/springBezier y RAM 0 (cerrado no dibuja nada).
Item {
    id: root

    property string title: ""
    property string message: ""
    property string icon: ""
    property string acceptText: "Aceptar"
    property string cancelText: "Cancelar"
    property bool danger: false
    property bool opened: false

    signal accepted
    signal rejected

    anchors.fill: parent
    visible: opened
    z: 11000

    function open(): void {
        opened = true;
        root.forceActiveFocus();
    }
    function close(): void {
        opened = false;
    }
    function accept(): void {
        close();
        accepted();
    }
    function reject(): void {
        close();
        rejected();
    }

    Keys.onEscapePressed: root.reject()
    Keys.onReturnPressed: root.accept()
    Keys.onEnterPressed: root.accept()

    // Velo oscuro: atenúa el fondo y captura el clic fuera (cierra como cancelar).
    Rectangle {
        anchors.fill: parent
        color: Theme.alpha(Theme.scrim, 0.45)
        opacity: root.opened ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.anim } }
        MouseArea {
            anchors.fill: parent
            enabled: root.opened
            onClicked: root.reject()
        }
    }

    Card {
        id: card
        anchors.centerIn: parent
        width: Math.min(420, root.width - 48)
        implicitHeight: col.implicitHeight + 48
        height: implicitHeight
        glassOn: true
        radius: Theme.radiusLarge
        opacity: root.opened ? 1 : 0
        scale: root.opened ? 1 : 0.9

        Behavior on opacity { NumberAnimation { duration: Theme.anim } }
        Behavior on scale {
            NumberAnimation {
                duration: Theme.animSlow
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.springBezier
            }
        }

        // El clic dentro del diálogo no debe cerrarlo.
        MouseArea { anchors.fill: parent }

        ColumnLayout {
            id: col
            anchors.fill: parent
            anchors.margins: 24
            spacing: 14

            Icon {
                visible: root.icon !== ""
                Layout.alignment: Qt.AlignHCenter
                text: root.icon
                size: 34
                color: root.danger ? Theme.error : Theme.primary
            }
            Txt {
                visible: root.title !== ""
                Layout.fillWidth: true
                text: root.title
                font.pixelSize: Theme.textLarge
                font.weight: Font.DemiBold
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
                horizontalAlignment: Text.AlignHCenter
            }
            Txt {
                visible: root.message !== ""
                Layout.fillWidth: true
                text: root.message
                color: Theme.fgMuted
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
                horizontalAlignment: Text.AlignHCenter
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 4
                spacing: 10
                PillButton {
                    Layout.fillWidth: true
                    text: root.cancelText
                    onClicked: root.reject()
                }
                PillButton {
                    Layout.fillWidth: true
                    text: root.acceptText
                    strong: !root.danger
                    danger: root.danger
                    onClicked: root.accept()
                }
            }
        }
    }
}
