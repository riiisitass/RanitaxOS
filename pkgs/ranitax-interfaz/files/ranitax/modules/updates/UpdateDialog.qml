import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components

// Diálogo nativo del actualizador con progreso y registro en vivo (pkexec ribbit update --progreso).
// Se monta en LazyPanel: 0 MB de RAM mientras permanece cerrado.
PanelWindow {
    id: win

    readonly property bool open: Updates.dialogOpen
    property real progress: 0

    visible: open || progress > 0.001
    screen: Wm.screen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "ranitax-updater"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: Theme.alpha(Theme.scrim, 0.40 * Math.min(1, progress))

    function runOpenAnim(v: bool): void {
        anim.to = v ? 1 : 0;
        anim.duration = Math.max(1, (v ? 320 : 180) * Theme.animMult);
        anim.easing.type = v ? Easing.OutCubic : Easing.InCubic;
        anim.restart();
    }
    Component.onCompleted: if (open) runOpenAnim(true)
    onOpenChanged: runOpenAnim(open)
    NumberAnimation { id: anim; target: win; property: "progress" }

    readonly property color statusColor: {
        if (Updates.updateStatus === "err") return Theme.error;
        if (Updates.updateStatus === "cancelled") return Theme.tertiary;
        return Theme.primary;
    }
    readonly property string statusIcon: {
        if (Updates.updateStatus === "ok") return "check_circle";
        if (Updates.updateStatus === "err") return "error";
        if (Updates.updateStatus === "cancelled") return "cancel";
        return "system_update_alt";
    }
    readonly property string statusTitle: {
        if (Updates.updateStatus === "ok") return "Actualización completada";
        if (Updates.updateStatus === "err") return "Error durante la actualización";
        if (Updates.updateStatus === "cancelled") return "Actualización cancelada";
        if (Updates.updating) return "Actualizando RanitaxOS…";
        return "Actualizador de RanitaxOS";
    }

    MouseArea {
        anchors.fill: parent
        enabled: win.open && !Updates.updating
        onClicked: Updates.dialogOpen = false
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(win.width - 64, 680)
        height: Math.min(win.height - 96, 540)
        radius: 26
        color: Theme.alpha(Theme.panelBase, 0.96)
        border.width: 1
        border.color: Theme.alpha(Theme.fg, 0.14)
        opacity: Math.min(1, win.progress * 1.5)
        scale: 0.94 + 0.06 * Math.min(1, win.progress)
        focus: win.open

        Keys.onEscapePressed: Updates.updating ? Updates.cancelUpdate() : (Updates.dialogOpen = false)
        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 24
            spacing: 14

            // Encabezado
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Rectangle {
                    implicitWidth: 44
                    implicitHeight: 44
                    radius: 14
                    color: Theme.alpha(win.statusColor, 0.18)
                    border.width: 1
                    border.color: Theme.alpha(win.statusColor, 0.45)
                    Icon {
                        anchors.centerIn: parent
                        text: win.statusIcon
                        size: 24
                        fill: 1
                        color: win.statusColor
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Txt {
                        Layout.fillWidth: true
                        text: win.statusTitle
                        font.pixelSize: Theme.textLarge + 1
                        font.weight: Font.Bold
                        color: Theme.primaryContainerFg
                    }
                    Txt {
                        Layout.fillWidth: true
                        text: Updates.finalText || Updates.stepText || (Updates.count > 0 ? Updates.count + " actualizaciones pendientes" : "Listo para revisar el sistema")
                        font.pixelSize: Theme.textSmall + 1
                        color: Theme.fgMuted
                        elide: Text.ElideRight
                    }
                }

                // Siempre activo: durante la actualización cancela (detiene pacman) y cierra
                IconButton {
                    icon: "close"
                    iconSize: 20
                    tooltip: Updates.updating ? (Updates.canAbort ? "Cancelar y cerrar" : "Cerrar (sigue en segundo plano)") : "Cerrar"
                    onClicked: Updates.updating ? Updates.cancelUpdate() : (Updates.dialogOpen = false)
                }
            }

            // Barra de avance por etapas
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 8
                radius: 4
                color: Theme.surfaceHigh
                clip: true

                Rectangle {
                    height: parent.height
                    radius: 4
                    width: Math.max(Updates.updating ? 24 : 0, parent.width * Updates.stepProgress)
                    color: win.statusColor
                    Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                }
            }

            // Avisos no bloqueantes (live sin instantánea, AUR en terminal, etc.)
            Rectangle {
                visible: Updates.warnings.length > 0
                Layout.fillWidth: true
                implicitHeight: warnCol.implicitHeight + 18
                radius: Theme.radius
                color: Theme.alpha(Theme.tertiary, 0.14)
                border.width: 1
                border.color: Theme.alpha(Theme.tertiary, 0.45)

                ColumnLayout {
                    id: warnCol
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 4
                    Repeater {
                        model: Updates.warnings
                        RowLayout {
                            required property string modelData
                            Layout.fillWidth: true
                            spacing: 8
                            Icon { text: "info"; size: 16; color: Theme.tertiary }
                            Txt {
                                Layout.fillWidth: true
                                text: modelData
                                font.pixelSize: Theme.textSmall
                                color: Theme.fg
                                wrapMode: Text.WordWrap
                            }
                        }
                    }
                }
            }

            // Registro desplazable del avance
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Theme.radius
                color: Theme.surface
                border.width: 1
                border.color: Theme.outlineVariant
                clip: true

                ListView {
                    id: logView
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 3
                    model: Updates.logs
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                    onCountChanged: Qt.callLater(() => logView.positionViewAtEnd())

                    delegate: Txt {
                        required property string modelData
                        width: logView.width - 10
                        text: modelData
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: Theme.textSmall
                        color: modelData.startsWith("› ") ? Theme.primary
                             : modelData.startsWith("Aviso:") ? Theme.tertiary
                             : Theme.fgMuted
                        wrapMode: Text.WrapAnywhere
                    }
                }

                Txt {
                    anchors.centerIn: parent
                    visible: Updates.logs.length === 0
                    text: Updates.updating ? "Esperando respuesta de ribbit…" : "Pulsa «Actualizar ahora» para ver el registro en vivo."
                    color: Theme.fgMuted
                    font.pixelSize: Theme.textSmall + 1
                }
            }

            // Acciones inferiores
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                PillButton {
                    text: "Abrir en terminal"
                    icon: "terminal"
                    enabled: !Updates.updating
                    onClicked: {
                        Updates.dialogOpen = false;
                        Updates.openTerminalUpdate();
                    }
                }

                Item { Layout.fillWidth: true }

                PillButton {
                    visible: !Updates.updating && Updates.updateStatus !== "ok"
                    text: Updates.updateStatus === "idle" ? "Actualizar ahora" : "Reintentar"
                    icon: "system_update_alt"
                    primary: true
                    onClicked: Updates.startUpdate()
                }

                PillButton {
                    visible: Updates.updating
                    text: Updates.canAbort ? "Cancelar" : "Seguir en segundo plano"
                    icon: "close"
                    onClicked: Updates.cancelUpdate()
                }

                PillButton {
                    visible: !Updates.updating
                    text: "Cerrar"
                    primary: Updates.updateStatus === "ok"
                    onClicked: Updates.dialogOpen = false
                }
            }
        }
    }
}
