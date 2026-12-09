import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components

// Menú de apagado: bloquear, cerrar sesión, suspender, reiniciar y apagar.
// Pantalla completa oscurecida con el reloj arriba; los botones suben uno tras otro.
PanelWindow {
    id: win

    readonly property bool open: Shell.sessionOpen
    property real progress: 0

    visible: open || progress > 0.001
    screen: Wm.screen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "ranitax-session"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: Theme.alpha(Theme.scrim, 0.34 * Math.min(1, progress))

    readonly property var actions: [
        { icon: "lock", label: "Bloquear", hint: "Super + L", say: "Bloquea la sesión actual.", confirm: false, run: () => Shell.lock() },
        { icon: "logout", label: "Cerrar sesión", hint: "", say: "Cierra la sesión y vuelve al inicio.", confirm: true, run: () => Wm.logout() },
        { icon: "bedtime", label: "Suspender", hint: "", say: "Suspende el equipo en memoria.", confirm: false, run: () => Quickshell.execDetached(["systemctl", "suspend"]) },
        { icon: "restart_alt", label: "Reiniciar", hint: "", say: "Reinicia el sistema.", confirm: true, run: () => Quickshell.execDetached(["systemctl", "reboot"]) },
        { icon: "power_settings_new", label: "Apagar", hint: "", say: "Apaga el equipo de forma segura.", confirm: true, run: () => Quickshell.execDetached(["systemctl", "poweroff"]) },
    ]
    property int current: 0
    // confirmación con cuenta atrás (Dialog.qml de la Fase 0) para las acciones que interrumpen el trabajo
    property int pendingIndex: -1
    property int confirmSecs: 10
    // Los botones se achican en pantallas angostas
    readonly property int buttonSize: Math.max(68, Math.min(112, Math.floor((width - 220) / actions.length) - 34))
    readonly property string user: Quickshell.env("USER") ?? ""

    // abrir con rebote; cerrar rápido
    function runOpenAnim(v: bool): void {
        anim.to = v ? 1 : 0;
        anim.duration = v ? 620 : 200;
        anim.easing.type = v ? Easing.OutCubic : Easing.InCubic;
        anim.restart();
        if (v) { current = 0; row.forceActiveFocus(); Sounds.play("whoosh"); }
    }
    Component.onCompleted: if (open) runOpenAnim(true)
    onOpenChanged: runOpenAnim(open)
    NumberAnimation { id: anim; target: win; property: "progress" }
    // 0 → 1 para el elemento i (el reloj es -1, los botones 0..4)
    function stage(i: int): real { return Math.max(0, Math.min(1, (progress - 0.1 - (i + 1) * 0.08) / 0.4)); }

    function run(i: int): void {
        // las acciones que interrumpen (cerrar sesión, reiniciar, apagar) piden confirmación con cuenta atrás
        if (actions[i].confirm) {
            pendingIndex = i;
            confirmSecs = 10;
            confirmDialog.open();
            countdown.restart();
            return;
        }
        Shell.sessionOpen = false;
        actions[i].run();
    }
    function doPending(): void {
        countdown.stop();
        if (pendingIndex < 0) return;
        const a = actions[pendingIndex];
        Shell.sessionOpen = false;
        a.run();
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    // La confirmación corre sola a los 10 s (útil si la pediste y te alejaste); Cancelar la detiene.
    Timer {
        id: countdown
        interval: 1000
        repeat: true
        onTriggered: { win.confirmSecs--; if (win.confirmSecs <= 0) confirmDialog.accept(); }
    }
    Dialog {
        id: confirmDialog
        anchors.fill: parent
        z: 1000
        title: win.pendingIndex >= 0 ? win.actions[win.pendingIndex].label + " el equipo" : ""
        message: win.pendingIndex >= 0 ? win.actions[win.pendingIndex].say : ""
        icon: win.pendingIndex >= 0 ? win.actions[win.pendingIndex].icon : ""
        danger: true
        acceptText: (win.pendingIndex >= 0 ? win.actions[win.pendingIndex].label : "Aceptar") + " (" + win.confirmSecs + ")"
        cancelText: "Cancelar"
        onAccepted: win.doPending()
        onRejected: countdown.stop()
    }

    MouseArea {
        anchors.fill: parent
        onClicked: Shell.sessionOpen = false
    }

    // Tarjeta flotante redondeada (sin MultiEffect ni blur para llvmpipe)
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(win.width - 64, cardCol.implicitWidth + 88)
        height: Math.min(win.height - 120, cardCol.implicitHeight + 68)
        radius: 28
        color: Theme.alpha(Theme.panelBase, 0.92)
        border.width: 1
        border.color: Theme.alpha(Theme.fg, 0.14)
        opacity: Math.min(1, win.progress * 1.6)
        scale: 0.94 + 0.06 * Math.min(1, win.progress)

        // Evita cerrar al hacer clic dentro de la tarjeta
        MouseArea { anchors.fill: parent }

        ColumnLayout {
            id: cardCol
            anchors.centerIn: parent
            spacing: 24

            // Detalle superior de acento
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 64
                implicitHeight: 4
                radius: 2
                color: Theme.primary
                opacity: 0.85 * win.stage(-1)
            }

            // Reloj y saludo dentro de la tarjeta
            ColumnLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 2
                opacity: win.stage(-1)
                transform: Translate { y: (1 - win.stage(-1)) * -14 }

                Txt {
                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.formatDateTime(clock.date, "HH:mm")
                    font.pixelSize: 78
                    font.weight: Font.Black
                    color: Theme.primaryContainerFg
                }
                Txt {
                    Layout.alignment: Qt.AlignHCenter
                    readonly property int h: clock.date.getHours()
                    text: (h < 20 && h >= 6 ? "Hasta luego" : "Buenas noches") + (win.user ? ", " + win.user : "")
                    font.pixelSize: Theme.textTitle
                    font.weight: Font.DemiBold
                    color: Theme.fgMuted
                }
            }

            // Botones + ranita lateral
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 34

                RowLayout {
                    id: row
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 20
                    focus: true

                    Keys.onEscapePressed: Shell.sessionOpen = false
                    Keys.onLeftPressed: win.current = (win.current + win.actions.length - 1) % win.actions.length
                    Keys.onRightPressed: win.current = (win.current + 1) % win.actions.length
                    Keys.onReturnPressed: win.run(win.current)
                    Keys.onEnterPressed: win.run(win.current)

                    Repeater {
                        model: win.actions

                        ColumnLayout {
                            id: item
                            required property var modelData
                            required property int index
                            readonly property bool selected: win.current === index
                            readonly property real k: win.stage(index)
                            spacing: 12
                            opacity: k
                            transform: Translate { y: (1 - item.k) * 32 }

                            Item {
                                Layout.alignment: Qt.AlignHCenter
                                implicitWidth: win.buttonSize
                                implicitHeight: win.buttonSize
                                scale: (item.selected ? 1.06 : 1) * (0.76 + 0.24 * item.k)
                                Behavior on scale { NumberAnimation { duration: Theme.animSlow; easing.type: Easing.OutBack } }

                                // Halo redondeado con la misma forma que el botón
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: parent.width + 16
                                    height: width
                                    radius: Math.round(width * 0.30)
                                    color: Theme.alpha(Theme.primary, 0.22)
                                    opacity: item.selected ? 1 : 0
                                    Behavior on opacity { NumberAnimation { duration: Theme.anim } }
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: Math.round(width * 0.30)
                                    color: item.selected ? Theme.primaryContainer : (Atomic.on ? Theme.alpha(Theme.veil, 0.10) : Theme.alpha(Theme.surfaceContainer, 0.92))
                                    border.width: item.selected ? 2 : 1
                                    border.color: item.selected ? Theme.primary : (Atomic.on ? Theme.alpha(Theme.veil, 0.26) : Theme.alpha(Theme.fg, 0.14))
                                    Behavior on color { ColorAnimation { duration: Theme.anim } }

                                    Icon {
                                        anchors.centerIn: parent
                                        text: item.modelData.icon
                                        size: Math.round(win.buttonSize * 0.40)
                                        fill: item.selected ? 1 : 0
                                        color: item.selected ? Theme.primaryContainerFg : Theme.fg
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: win.current = item.index
                                    onClicked: win.run(item.index)
                                }
                            }
                            Txt {
                                Layout.alignment: Qt.AlignHCenter
                                text: item.modelData.label
                                color: item.selected ? Theme.primaryContainerFg : Theme.fg
                                font.pixelSize: Theme.textNormal + 1
                                font.weight: item.selected ? Font.Bold : Font.Medium
                            }
                            Txt {
                                Layout.alignment: Qt.AlignHCenter
                                text: item.modelData.hint || " "
                                color: Theme.alpha(Theme.fgMuted, 0.72)
                                font.pixelSize: Theme.textSmall
                            }
                        }
                    }
                }

                // Separador y mascota con descripción de la acción seleccionada
                Rectangle {
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: 1
                    implicitHeight: win.buttonSize + 24
                    color: Theme.alpha(Theme.fg, 0.12)
                    visible: win.width >= 1040
                    opacity: win.stage(5)
                }

                Column {
                    id: sideFrog
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 16
                    visible: win.width >= 1040
                    opacity: win.stage(5)
                    transform: Translate { x: (1 - win.stage(5)) * 22 }
                    Spin {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.round(win.buttonSize * 1.05); height: width
                        running: win.open
                    }
                    Txt {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 176
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: win.actions[win.current].say
                        font.pixelSize: Theme.textSmall + 1
                        font.italic: true
                        color: Theme.fgMuted
                    }
                }
            }

            // Ayuda de teclado dentro de la tarjeta
            Txt {
                Layout.alignment: Qt.AlignHCenter
                text: "← → para elegir · Enter para confirmar · Esc para volver"
                color: Theme.alpha(Theme.fgMuted, 0.72)
                font.pixelSize: Theme.textSmall
                opacity: win.stage(5)
            }
        }
    }
}
