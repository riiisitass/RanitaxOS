import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// Franja invisible en el borde de arriba, centrada donde aparece el panel de la hora:
// si el mouse se queda un momento, el panel baja solo. No molesta en juegos o videos
// a pantalla completa ni cuando hay otro panel abierto.
PanelWindow {
    id: zone

    screen: Wm.screen
    visible: !(Wm.active?.fullscreen ?? false)
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "ranitax-dashboard-zone"
    exclusionMode: ExclusionMode.Ignore
    // Con música sonando, el centro es de la píldora de música (que se agranda al pasar el mouse): la franja del
    // panel pasa a su lado derecho, así cada zona hace lo suyo y no compiten.
    readonly property bool musicOn: !!Media.player && !Serp.on && Settings.layout.topBar.island
    readonly property int screenW: screen?.width ?? 1920
    readonly property int musicHalf: 224                       // mitad del reproductor grande (430 px) + margen
    anchors { top: true; left: musicOn }
    margins.left: musicOn ? Math.round(screenW / 2) + musicHalf : 0
    implicitWidth: musicOn ? Math.max(120, Math.min(240, Math.round(screenW / 2) - musicHalf - 16))
                           : Math.min(700, screenW - 40)
    implicitHeight: musicOn ? 8 : 4
    color: "transparent"

    HoverHandler {
        id: h
        onHoveredChanged: {
            Shell.dashboardZoneHovered = hovered;
            if (hovered) delay.restart(); else delay.stop();
        }
    }
    // un instante de espera: así no se abre al pasar el mouse de largo
    Timer {
        id: delay
        interval: 250
        onTriggered: Shell.hoverDashboard()
    }
}
