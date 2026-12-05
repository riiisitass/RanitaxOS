import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components

// Novedades: después de actualizar RanitaxOS, aparece una vez con lo nuevo (Shell.novedades). En una instalación
// nueva no sale (ya está la bienvenida) ni en la sesión en vivo. Para verla otra vez: qs -c ranitax ipc call shell whatsNew
// Idea tomada de Quantum Linux 2.0 (GPL-3.0-or-later, ver CREDITOS.md).
PanelWindow {
    id: win

    property bool open: false
    property real progress: 0

    // lo nuevo (la primera línea es la más importante)
    readonly property var items: [
        { i: "self_improvement", t: "Modos", d: "Relajación, Concentración, Noche o los tuyos: cambian varias cosas a la vez, como en el celular." },
        { i: "widgets", t: "Widgets en el escritorio", d: "Reloj, clima, notas y uso del PC sobre tu fondo. Agrégalos con clic derecho en el escritorio." },
        { i: "person", t: "Perfiles", d: "Trabajo y estudio, Gaming o Completo: deja todo listo de una vez en Personalizar → Perfil." },
        { i: "move_to_inbox", t: "Pasar desde Windows", d: "Trae tus documentos, fotos, música y favoritos desde la partición de Windows." },
        { i: "apps", t: "Menú Inicio a tu gusto", d: "Tarjeta, desde la esquina o pantalla completa. Quita del menú las apps que no usas." },
        { i: "keyboard", t: "Luz del teclado", d: "Enciéndela o cambia su brillo desde el centro de control." },
        { i: "battery_alert", t: "Aviso de batería baja", d: "Te avisa al 20 %, 10 % y 5 % para que no se apague de golpe." },
        { i: "monitor", t: "Monitores que se recuerdan", d: "La resolución, posición y escala que elijas se mantienen al reiniciar." }
    ]

    visible: open || progress > 0.001
    screen: Wm.screen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "ranitax-whatsnew"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"

    onOpenChanged: {
        anim.to = open ? 1 : 0;
        anim.duration = open ? 650 : 240;
        anim.easing.type = open ? Easing.OutCubic : Easing.InCubic;
        anim.restart();
    }
    NumberAnimation { id: anim; target: win; property: "progress" }
    function stage(i: real): real { return Math.max(0, Math.min(1, (progress - 0.1 - i * 0.06) / 0.5)); }
    // al terminar de cerrarse se descarga (shell.qml deja de pedirla)
    onProgressChanged: if (!open && progress <= 0.001) Shell.whatsNewRequested = false

    function show(): void { open = true; }
    function done(): void { Settings.setUi("lastVersion", Shell.novedades); open = false; }

    Timer { id: openTimer; interval: 2500; running: true; onTriggered: win.show() }

    Component.onCompleted: Shell.whatsNew = win
    Component.onDestruction: if (Shell.whatsNew === win) Shell.whatsNew = null

    // ---------------------------------------------------------------- fondo
    Rectangle { anchors.fill: parent; color: Theme.alpha(Theme.scrim, 0.62); opacity: win.progress }
    MouseArea { anchors.fill: parent; enabled: win.open }

    Item {
        anchors.fill: parent
        focus: win.open
        Keys.onEscapePressed: win.done()
        Keys.onReturnPressed: win.done()
    }

    // ---------------------------------------------------------------- tarjeta
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(parent.width - 80, 1040)
        height: Math.min(parent.height - 80, head.implicitHeight + grid.implicitHeight + foot.implicitHeight + 136)
        radius: Theme.radiusLarge + 8
        color: Theme.panelBase
        border.width: 1
        border.color: Theme.alpha(Theme.fg, 0.08)
        opacity: win.stage(0)
        scale: 0.94 + 0.06 * win.stage(0)
        transform: Translate { y: (1 - win.stage(0)) * 30 }
        clip: true

        ColumnLayout {
            id: body
            anchors.fill: parent
            anchors.margins: 44
            spacing: 24

            // cabecera
            RowLayout {
                id: head
                Layout.fillWidth: true
                spacing: 24
                opacity: win.stage(1)
                Image {
                    source: Theme.mark
                    sourceSize: Qt.size(160, 160)
                    Layout.preferredWidth: 80; Layout.preferredHeight: 80
                    visible: status === Image.Ready
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Txt { Layout.fillWidth: true; text: "NOVEDADES"; color: Theme.fgMuted; font.pixelSize: Theme.textNormal; font.weight: Font.DemiBold; font.letterSpacing: 2; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
                    Txt { Layout.fillWidth: true; text: "RanitaxOS " + Shell.novedades; font.pixelSize: 40; font.weight: Font.Black; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
                    Txt { Layout.fillWidth: true; text: "Esto es lo nuevo. Ya está todo listo para usar."; color: Theme.fgMuted; font.pixelSize: Theme.textNormal + 1; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
                }
            }

            // lo nuevo (con desplazamiento si la pantalla es de 720p/768p para no cortar el pie)
            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: grid.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                GridLayout {
                    id: grid
                    width: parent.width
                    columns: card.width > 860 ? 2 : 1
                    columnSpacing: 16; rowSpacing: 16
                    Repeater {
                        model: win.items
                        Rectangle {
                            id: it
                            required property var modelData
                            required property int index
                            Layout.fillWidth: true
                            implicitHeight: 88
                            radius: Theme.radiusLarge
                            color: Theme.surfaceHigh
                            opacity: win.stage(2 + index * 0.6)
                            transform: Translate { y: (1 - win.stage(2 + it.index * 0.6)) * 16 }
                            RowLayout {
                                anchors.fill: parent; anchors.margins: 16
                                spacing: 16
                                Rectangle {
                                    implicitWidth: 52; implicitHeight: 52; radius: 16
                                    color: it.index === 0 ? Theme.primary : Theme.alpha(Theme.primary, 0.14)
                                    Icon { anchors.centerIn: parent; text: it.modelData.i; size: 26; fill: 1; color: it.index === 0 ? Theme.primaryFg : Theme.primary }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 4
                                    Txt { Layout.fillWidth: true; text: it.modelData.t; font.weight: Font.Bold; font.pixelSize: Theme.textNormal + 2; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
                                    Txt { Layout.fillWidth: true; text: it.modelData.d; color: Theme.fgMuted; font.pixelSize: Theme.textSmall + 1; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
                                }
                            }
                        }
                    }
                }
            }

            RowLayout {
                id: foot
                Layout.fillWidth: true
                spacing: 16
                opacity: win.stage(4)
                Txt { Layout.fillWidth: true; text: "Lo encuentras todo en el menú Inicio y en Personalizar."; color: Theme.fgMuted; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
                PillButton { strong: true; icon: "arrow_forward"; text: "Empezar"; onClicked: win.done() }
            }
        }
    }
}
