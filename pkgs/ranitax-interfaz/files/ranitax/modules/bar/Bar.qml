import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components

// Barra superior: píldora de RanitaxOS y app activa | reloj al centro | bandeja, estado,
// avisos y apagado. Flotante (píldoras sueltas) o pegada (franja completa), según Personalizar. Con el modo «una sola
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
        // solo se reserva hasta el borde de abajo de las píldoras (el resto de la franja es aire transparente)
        exclusiveZone: visible && !covered ? (floating ? Math.round(implicitHeight / 2 + 3 + Theme.barPillHeight / 2) : implicitHeight) : 0
        color: "transparent"

        // Píldoras flotando sobre una ventana maximizada se ven sueltas: con la ventana activa de esta pantalla
        // maximizada, la barra sube y deja de reservar espacio (la ventana usa todo el alto). Vuelve al llevar
        // el mouse al borde de arriba o mientras uno de sus paneles está abierto. La pegada es una franja: se queda.
        readonly property bool covered: floating && (Settings.layout.topBar.autohideMax ?? true) && !!Wm.active
            && (Wm.active.maximized || Wm.active.fullscreen)
            && (Wm.active.screens?.[0]?.name ?? "") === (modelData?.name ?? "")
        readonly property bool panelOpen: Shell.dashboardOpen || Shell.controlCenterOpen || Shell.calendarOpen
            || Shell.ranitaxMenuOpen || Shell.sessionOpen
        property bool peeking: false
        readonly property bool tucked: covered && !peeking && !panelOpen
        onTuckedChanged: Shell.setTopHidden(modelData?.name ?? "", tucked)
        Component.onDestruction: Shell.setTopHidden(modelData?.name ?? "", false)
        // Escondida solo recibe el mouse la franja de arriba; lo demás es de la ventana. La franja deja libre la
        // esquina de los botones de la ventana maximizada (cerrar, maximizar, minimizar) y pide una pausa breve:
        // ir hacia la «×» y pasarse al borde ya no baja la barra encima de los botones.
        readonly property int buttonsCorner: Settings.windows.titlebars ? 240 : 0
        mask: tucked ? peekRegion : null
        Region { id: peekRegion; item: peekStrip }
        Item {
            id: peekStrip
            x: Settings.windows.buttonsLeft ? bar.buttonsCorner : 0
            width: parent.width - bar.buttonsCorner; height: 3
            HoverHandler {
                onHoveredChanged: {
                    if (hovered) { unpeek.stop(); peekDelay.restart(); }
                    else peekDelay.stop();
                }
            }
        }
        Timer { id: peekDelay; interval: 280; onTriggered: bar.peeking = true }
        Timer { id: unpeek; interval: 700; onTriggered: bar.peeking = false }
        onCoveredChanged: if (!covered) { peeking = false; peekDelay.stop(); }

        // El centro es el lugar del reloj: con la isla encendida la isla es el reloj; sin ella,
        // la barra pone el suyo. Con el reloj grande del escritorio a la vista no hace falta ninguno.
        readonly property bool islandOn: !Serp.on && Settings.layout.topBar.island
        readonly property bool desktopClock: Shell.desktopClockVisibleOn(modelData)
        // la isla ocupada (música, aviso) no muestra la hora: mientras tanto va a la derecha
        readonly property bool islandBusy: islandOn && !Shell.islandClock[modelData?.name ?? ""]

        Item {
            id: slide
            anchors.fill: parent
            opacity: bar.tucked ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
            transform: Translate {
                y: bar.tucked ? -bar.implicitHeight : 0
                Behavior on y { NumberAnimation { duration: Theme.animSlow; easing.type: Easing.OutCubic } }
            }
            HoverHandler { onHoveredChanged: if (bar.peeking) hovered ? unpeek.stop() : unpeek.restart() }

            // franja completa (modo pegada)
            Rectangle {
                anchors.fill: parent
                visible: !bar.floating
                color: Theme.alpha(Theme.panelBase, Theme.glassOpacity("bar"))
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.alpha(Theme.fg, 0.08) }
            }

            // Izquierda: una sola píldora con el menú RanitaxOS, el Modo Juego y la app activa
            BarGroup {
                id: leftGroup
                floating: bar.floating
                anchors.left: parent.left
                anchors.leftMargin: bar.floating ? 10 : 6
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: bar.floating ? 3 : 0

                // Botón principal RanitaxOS (abre RanitaxMenu.qml)
                BarSegment {
                    id: ranitaxBtn
                    readonly property bool open: Shell.ranitaxMenuOpen
                    padH: 12
                    active: open
                    tone: Theme.primary
                    neutral: false
                    onClicked: Shell.toggleRanitaxMenu()
                    Image {
                        Layout.preferredWidth: 20; Layout.preferredHeight: 20
                        source: Theme.mark
                        sourceSize: Qt.size(48, 48)
                        fillMode: Image.PreserveAspectFit
                        cache: false
                        rotation: ranitaxBtn.hovered ? -8 : 0
                        Behavior on rotation {
                            NumberAnimation { duration: Theme.anim; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.springBezier }
                        }
                    }
                    Txt {
                        Layout.maximumWidth: 90
                        text: "Ranitax"
                        font.weight: Font.Bold
                        color: ranitaxBtn.open ? Theme.primary : Theme.fg
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignVCenter
                    }
                    Icon {
                        text: "expand_more"
                        size: 16
                        color: ranitaxBtn.open ? Theme.primary : Theme.fgMuted
                        rotation: ranitaxBtn.open ? 180 : 0
                        Behavior on rotation {
                            NumberAnimation { duration: Theme.anim; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.springBezier }
                        }
                    }
                }

                // Modo Juego encendido: tramo con el acento; al tocarlo se apaga
                BarDivider { visible: gameSeg.visible }
                BarSegment {
                    id: gameSeg
                    visible: Shell.gameMode
                    active: true
                    tone: Theme.primary
                    neutral: false
                    onClicked: Shell.setGameMode(false)
                    Icon { text: "sports_esports"; size: 16; fill: 1; color: Theme.primary }
                    Txt {
                        Layout.maximumWidth: 70
                        text: "Juego"
                        font.pixelSize: Theme.textSmall
                        font.weight: Font.Bold
                        color: Theme.primary
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                // App activa (solo cuando hay una ventana abierta)
                BarDivider { visible: activeApp.visible }
                BarSegment {
                    id: activeApp
                    readonly property var win: Wm.active && !Wm.isMin(Wm.active) ? Wm.active : null
                    visible: Settings.layout.topBar.showApp && !!win
                    interactive: false
                    padH: 8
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
                        Layout.maximumWidth: Math.max(80, bar.width * 0.25 - 40)
                        text: Wm.winName(activeApp.win)
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignVCenter
                    }
                    Rectangle {
                        Layout.preferredWidth: 24
                        Layout.preferredHeight: 24
                        radius: 6
                        color: minArea.containsMouse ? Theme.alpha(Theme.fg, 0.12) : "transparent"
                        Behavior on color { ColorAnimation { duration: Theme.animFast } }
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

            // Centro: reloj propio de la barra cuando no hay isla (Loader: sin isla apagada no cuesta nada)
            Loader {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: bar.floating ? 3 : 0
                active: !bar.islandOn && !bar.desktopClock
                sourceComponent: CenterClock { floating: bar.floating }
            }

            // Derecha: tarjetas modulares RanitaxOS (bandeja, estado + insignia batería, fecha + notificaciones, botón de sesión)
            SystemArea {
                anchors.right: parent.right
                anchors.rightMargin: bar.floating ? 10 : 6
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: bar.floating ? 3 : 0
                window: bar
                compact: bar.width < 1300
                // la hora vive al centro; a la derecha solo aparece mientras la isla está ocupada
                clockMode: bar.islandBusy && !bar.desktopClock ? "time" : "none"
                segmented: true
                floating: bar.floating
            }
        }
    }
}
