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
    color: Theme.alpha(Theme.scrim, 0.62 * Math.min(1, progress))

    readonly property var actions: [
        { icon: "lock", label: "Bloquear", hint: "Super + L", say: "Bloquea la sesión actual.", run: () => Shell.lock() },
        { icon: "logout", label: "Cerrar sesión", hint: "", say: "Cierra la sesión y vuelve al inicio.", run: () => Wm.logout() },
        { icon: "bedtime", label: "Suspender", hint: "", say: "Suspende el equipo en memoria.", run: () => Quickshell.execDetached(["systemctl", "suspend"]) },
        { icon: "restart_alt", label: "Reiniciar", hint: "", say: "Reinicia el sistema.", run: () => Quickshell.execDetached(["systemctl", "reboot"]) },
        { icon: "power_settings_new", label: "Apagar", hint: "", say: "Apaga el equipo de forma segura.", run: () => Quickshell.execDetached(["systemctl", "poweroff"]) },
    ]
    property int current: 0
    // Los botones se achican en pantallas angostas
    readonly property int buttonSize: Math.max(72, Math.min(124, Math.floor((width - 80) / actions.length) - 30))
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
        Shell.sessionOpen = false;
        actions[i].run();
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    MouseArea {
        anchors.fill: parent
        onClicked: Shell.sessionOpen = false
    }

    // reloj y saludo
    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: row.top
        anchors.bottomMargin: Math.round(win.height * 0.09)
        spacing: 2
        opacity: win.stage(-1)
        transform: Translate { y: (1 - win.stage(-1)) * -24 }

        Txt {
            Layout.alignment: Qt.AlignHCenter
            text: Qt.formatDateTime(clock.date, "HH:mm")
            font.pixelSize: 96
            font.weight: Font.Black
            color: "white"
        }
        Txt {
            Layout.alignment: Qt.AlignHCenter
            readonly property int h: clock.date.getHours()
            text: (h < 20 && h >= 6 ? "Hasta luego" : "Buenas noches") + (win.user ? ", " + win.user : "")
            font.pixelSize: Theme.textTitle
            font.weight: Font.DemiBold
            color: Theme.alpha("white", 0.75)
        }
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 26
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
                spacing: 14
                opacity: k
                transform: Translate { y: (1 - item.k) * 60 }

                Item {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: win.buttonSize
                    implicitHeight: win.buttonSize
                    scale: (item.selected ? 1.08 : 1) * (0.7 + 0.3 * item.k)
                    Behavior on scale { NumberAnimation { duration: Theme.animSlow; easing.type: Easing.OutBack } }

                    // halo detrás del botón elegido
                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width + 22
                        height: width
                        radius: width / 2
                        color: Theme.alpha(Theme.primary, 0.24)
                        opacity: item.selected ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Theme.anim } }
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: width * 0.32
                        color: item.selected ? Theme.primaryContainer : Theme.alpha(Theme.surface, 0.88)
                        border.width: item.selected ? 2 : 1
                        border.color: item.selected ? Theme.primary : Theme.alpha("white", 0.12)
                        Behavior on color { ColorAnimation { duration: Theme.anim } }

                        Icon {
                            anchors.centerIn: parent
                            text: item.modelData.icon
                            size: Math.round(win.buttonSize * 0.4)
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
                    color: "white"
                    font.pixelSize: Theme.textLarge
                    font.weight: item.selected ? Font.Bold : Font.Medium
                }
                Txt {
                    Layout.alignment: Qt.AlignHCenter
                    text: item.modelData.hint || " "
                    color: Theme.alpha("white", 0.5)
                    font.pixelSize: Theme.textSmall
                }
            }
        }
    }

    // Indicador animado y descripción de la acción seleccionada
    Column {
        anchors.left: row.right
        anchors.leftMargin: Math.max(30, Math.min(70, (win.width - row.width) / 2 - 190))
        anchors.verticalCenter: row.verticalCenter
        anchors.verticalCenterOffset: -20
        spacing: 22
        visible: win.width - row.width > 380
        opacity: win.stage(5)
        transform: Translate { x: (1 - win.stage(5)) * 40 }
        Spin {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.round(win.buttonSize * 1.15); height: width
            running: win.open
        }
        Txt {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 200
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: win.actions[win.current].say
            font.pixelSize: Theme.textSmall + 1
            font.italic: true
            color: Theme.alpha("white", 0.7)
        }
    }

    // ayuda abajo (por encima del dock para no superponerse)
    Txt {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 96
        text: "← → para elegir · Enter para confirmar · Esc para volver"
        color: Theme.alpha("white", 0.55)
        opacity: win.stage(5)
    }
}
