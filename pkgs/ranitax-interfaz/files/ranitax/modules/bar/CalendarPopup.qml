import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components

// Desplegable de la fecha: se abre junto al reloj que lo pidió (centro o derecha; abajo si la barra va abajo) con el
// calendario del mes y un acceso al panel del medio. Cargado bajo LazyPanel (0 RAM cerrado).
PanelWindow {
    id: win

    readonly property bool open: Shell.calendarOpen
    property real progress: 0
    // barra abajo (estilo «una sola barra» o dock arriba): el desplegable sube desde abajo
    readonly property bool fromBottom: Settings.layout.style === "single" && Settings.dock.position !== "top"
    readonly property bool floatingBar: Atomic.on || Settings.layout.topBar.floating
    // abierto desde el reloj central de la barra: baja centrado bajo él
    readonly property bool centered: Shell.calendarAnchor === "center" && !fromBottom

    visible: open || progress > 0.001
    screen: Wm.screen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "ranitax-calendario"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"

    function runOpenAnim(v: bool): void {
        anim.to = v ? 1 : 0;
        anim.duration = v ? Theme.animSlow : 140;
        anim.easing.type = v ? Theme.easeOpen : Easing.InCubic;
        anim.restart();
    }
    Component.onCompleted: if (open) { runOpenAnim(true); card.forceActiveFocus(); }
    onOpenChanged: { runOpenAnim(open); if (open) card.forceActiveFocus(); }
    NumberAnimation { id: anim; target: win; property: "progress" }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    MouseArea {
        anchors.fill: parent
        enabled: win.open
        onClicked: Shell.calendarOpen = false
    }

    Card {
        id: card
        x: win.centered ? Math.round((parent.width - width) / 2) : parent.width - width - 10
        y: win.fromBottom ? parent.height - height - Math.round(76 * Theme.dockScale) - 8
                          : (win.floatingBar ? 58 : 50) + Math.max(0, Theme.barDensityPad)
        width: 324
        implicitHeight: col.implicitHeight + 32
        radius: Theme.radiusLarge
        color: Theme.alpha(Theme.surface, Math.max(0.95, Theme.glassOpacity("panels")))
        border.width: 1
        border.color: Theme.alpha(Theme.fg, 0.1)
        opacity: Math.min(1, win.progress)
        scale: 0.94 + 0.06 * win.progress
        transformOrigin: win.fromBottom ? Item.BottomRight : (win.centered ? Item.Top : Item.TopRight)
        transform: Translate { y: (1 - win.progress) * (win.fromBottom ? 10 : -10) }
        focus: true
        Keys.onEscapePressed: Shell.calendarOpen = false

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            id: col
            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
            anchors.margins: 16
            spacing: 12

            // hoy, en grande
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Txt {
                    Layout.fillWidth: true
                    text: { const t = Theme.locale.toString(clock.date, "dddd"); return t.charAt(0).toUpperCase() + t.slice(1); }
                    color: Theme.primary; font.weight: Font.Bold
                    elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
                }
                Txt {
                    Layout.fillWidth: true
                    text: Theme.locale.toString(clock.date, "d 'de' MMMM")
                    font.pixelSize: Theme.textLarge + 6; font.weight: Font.Bold
                    elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
                }
            }

            MonthCalendar { Layout.fillWidth: true }

            PillButton {
                Layout.fillWidth: true
                icon: "space_dashboard"
                text: "Abrir el panel"
                tooltip: "Clima, música, notas y más"
                onClicked: Shell.toggleDashboard()
            }
        }
    }
}
