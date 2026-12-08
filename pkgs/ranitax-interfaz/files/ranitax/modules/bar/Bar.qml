import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components

// Barra superior: app activa | bandeja, estado, hora y apagado. Flotante (secciones
// sueltas) o pegada (franja completa), según Personalizar. Con el modo «una sola
// barra» no se muestra: todo va en la barra de tareas (Dock.qml).
Variants {
    model: Quickshell.screens

    PanelWindow {
        id: bar

        required property ShellScreen modelData

        readonly property bool floating: Atomic.on || Settings.layout.topBar.floating
        readonly property bool allowed: Shell.showChromeOn(modelData)

        screen: modelData
        visible: allowed && Settings.layout.style !== "single" && Settings.dock.position !== "top"
        WlrLayershell.namespace: "ranitax-bar"
        anchors { top: true; left: true; right: true }
        implicitHeight: (floating ? 54 : 46) + Theme.barDensityPad
        // cristal de las píldoras de la barra: más claro que el de los paneles, para que se vea el fondo detrás
        readonly property real barGlassDim: Theme.glassClarity
        // solo se reserva hasta el borde de abajo de las píldoras (el resto de la franja es aire transparente)
        exclusiveZone: visible ? (floating ? 50 : implicitHeight) : 0
        color: "transparent"

        // franja completa (modo pegada)
        Rectangle {
            anchors.fill: parent
            visible: !bar.floating
            color: Theme.alpha(Theme.panelBase, Theme.glassOpacity("bar"))
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.alpha(Theme.fg, 0.08) }
        }

        component Section: Card {
            radius: 13
            glassOn: Atomic.on && bar.floating
            glassDim: bar.barGlassDim
            color: bar.floating ? Theme.alpha(Theme.panelBase, Theme.glassOpacity("bar")) : "transparent"
            border.width: bar.floating && !glassOn ? 1 : 0
            border.color: Theme.alpha(Theme.fg, 0.10)
            implicitHeight: 40
            implicitWidth: row.implicitWidth + 12
            default property alias content: row.data
            RowLayout {
                id: row
                anchors.centerIn: parent
                spacing: 4
            }
        }

        // Izquierda: menú propio de RanitaxOS (rana interactiva) + indicador de Modo Juego + app activa
        RowLayout {
            anchors.left: parent.left
            anchors.leftMargin: bar.floating ? 10 : 6
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: bar.floating ? 3 : 0
            spacing: 6

            // Botón principal RanitaxOS (abre RanitaxMenu.qml)
            Card {
                id: ranitaxBtn
                readonly property bool open: Shell.ranitaxMenuOpen
                radius: 13
                glassOn: Atomic.on && bar.floating
                glassDim: bar.barGlassDim
                stateColor: open ? Theme.alpha(Theme.primary, 0.22) : menuArea.containsMouse ? Theme.alpha(Theme.fg, 0.08) : "transparent"
                color: open ? Theme.alpha(Theme.primary, 0.22)
                     : menuArea.containsMouse ? Theme.surfaceHigh
                     : (bar.floating ? Theme.alpha(Theme.panelBase, Theme.glassOpacity("bar")) : "transparent")
                border.width: glassOn ? 0 : (open ? 1 : (bar.floating ? 1 : 0))
                border.color: open ? Theme.primary : Theme.alpha(Theme.fg, 0.10)
                implicitHeight: 40
                implicitWidth: btnRow.implicitWidth + 18
                Behavior on color { ColorAnimation { duration: Theme.animFast } }

                RowLayout {
                    id: btnRow
                    anchors.centerIn: parent
                    spacing: 6
                    Image {
                        Layout.preferredWidth: 20; Layout.preferredHeight: 20
                        source: Theme.mark
                        sourceSize: Qt.size(48, 48)
                        fillMode: Image.PreserveAspectFit
                        cache: false
                    }
                    Txt {
                        text: "Ranitax"
                        font.weight: Font.Bold
                        color: ranitaxBtn.open ? Theme.primary : Theme.fg
                    }
                    Icon {
                        text: ranitaxBtn.open ? "expand_less" : "expand_more"
                        size: 16
                        color: ranitaxBtn.open ? Theme.primary : Theme.fgMuted
                    }
                }
                MouseArea {
                    id: menuArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Shell.toggleRanitaxMenu()
                }
            }

            // Insignia activa cuando Modo Juego está encendido
            Card {
                visible: Shell.gameMode
                radius: height / 2
                color: Theme.alpha(Theme.primary, 0.18)
                border.width: 1
                border.color: Theme.alpha(Theme.primary, 0.5)
                implicitHeight: 36
                implicitWidth: gmRow.implicitWidth + 16
                RowLayout {
                    id: gmRow; anchors.centerIn: parent; spacing: 5
                    Icon { text: "sports_esports"; size: 16; fill: 1; color: Theme.primary }
                    Txt { text: "Juego"; font.pixelSize: Theme.textSmall; font.weight: Font.Bold; color: Theme.primary }
                }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: Shell.setGameMode(false)
                }
            }

            // App activa (solo cuando hay una ventana abierta)
            Section {
                id: activeApp
                readonly property var win: Wm.active && !Wm.isMin(Wm.active) ? Wm.active : null
                visible: Settings.layout.topBar.showApp && !!win
                Item {
                    implicitWidth: 22
                    implicitHeight: 22
                    AppIcon {
                        anchors.fill: parent
                        size: 20
                        name: Wm.winIcon(activeApp.win)
                    }
                }
                Txt {
                    Layout.leftMargin: 2
                    Layout.rightMargin: 4
                    Layout.maximumWidth: Math.max(80, bar.width * 0.25 - 40)
                    text: Wm.winName(activeApp.win)
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Rectangle {
                    Layout.preferredWidth: 24
                    Layout.preferredHeight: 24
                    Layout.rightMargin: 2
                    radius: 6
                    color: minArea.containsMouse ? Theme.alpha(Theme.fg, 0.12) : "transparent"
                    Icon {
                        anchors.centerIn: parent
                        text: "remove"
                        size: 15
                        color: minArea.containsMouse ? Theme.fg : Theme.fgMuted
                    }
                    MouseArea {
                        id: minArea
                        // se ve de 24 px, pero se puede tocar en 36×36 (mínimo de la guía de diseño)
                        anchors.fill: parent
                        anchors.margins: -6
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (activeApp.win) Wm.minimize(activeApp.win)
                    }
                }
            }
        }

        // Derecha: tarjetas modulares RanitaxOS (bandeja, estado + insignia batería, fecha + notificaciones, botón de sesión)
        SystemArea {
            anchors.right: parent.right
            anchors.rightMargin: bar.floating ? 10 : 6
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: bar.floating ? 3 : 0
            window: bar
            compact: bar.width < 1300
            islandAware: true
            segmented: true
            floating: bar.floating
        }
    }
}
