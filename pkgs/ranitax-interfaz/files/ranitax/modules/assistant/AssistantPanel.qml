import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import qs.services
import qs.components

// Asistente con IA local: un panel a la derecha con la conversación. Todo pasa en este equipo
// (services/Assistant.qml + ranitax-ia). Se carga con LazyPanel: cerrado no ocupa memoria.
PanelWindow {
    id: win

    readonly property bool open: Shell.assistantOpen
    property real progress: 0
    visible: open || progress > 0.001
    function runOpenAnim(v: bool): void {
        anim.to = v ? 1 : 0;
        anim.duration = Math.max(1, v ? Theme.animPanel : Theme.anim);
        anim.easing.type = v ? Theme.easeOpen : Easing.InCubic;
        anim.restart();
        if (v) input.forceActiveFocus();
    }
    Component.onCompleted: if (open) runOpenAnim(true)
    onOpenChanged: runOpenAnim(open)
    NumberAnimation { id: anim; target: win; property: "progress" }

    screen: Wm.screen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "ranitax-panel"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Normal
    color: "transparent"

    MouseArea {
        anchors.fill: parent
        enabled: win.open
        onClicked: Shell.assistantOpen = false
    }

    // con el panel abierto: preguntar desde un script (qs -c ranitax ipc call assistant ask "…")
    IpcHandler {
        target: "assistant"
        function ask(text: string): void { Assistant.ask(text); }
        function last(): string { return Assistant.busy ? "(respondiendo)" : Assistant.lastReply(); }
        function phase(): string { return win.phase; }
    }

    // qué muestra el cuerpo del panel
    readonly property string phase: Shell.gameMode ? "juego"
        : !Assistant.statusLoaded ? "cargando"
        : Assistant.engine === "" ? "motor"
        : !Assistant.ready ? "iniciando"
        : (Assistant.models.length === 0 || Assistant.pulling !== "") ? "modelo"
        : "chat"

    Card {
        id: panel
        width: Math.min(440, win.width - 32)
        anchors { top: parent.top; bottom: parent.bottom; right: parent.right; margins: 16 }
        anchors.rightMargin: 16 - (1 - win.progress) * 48
        opacity: win.progress

        // los clics dentro del panel no lo cierran
        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            // ------------------------------------------------ cabecera
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Icon { text: "neurology"; size: 24; color: Theme.primary; fill: 1 }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Txt {
                        Layout.fillWidth: true
                        text: "Asistente"
                        font.pixelSize: Theme.textLarge
                        font.weight: Font.DemiBold
                    }
                    Txt {
                        Layout.fillWidth: true
                        text: Assistant.model !== "" ? Assistant.model : "Sin modelo"
                        font.pixelSize: Theme.textSmall
                        color: Theme.fgMuted
                    }
                }
                IconButton {
                    icon: "swap_horiz"
                    visible: Assistant.models.length > 1 && !Assistant.busy
                    tooltip: "Cambiar de modelo"
                    onClicked: {
                        const names = Assistant.models.map(m => m.name);
                        const next = names[(names.indexOf(Assistant.model) + 1) % names.length];
                        Settings.set("ai", "model", next);
                    }
                }
                IconButton {
                    icon: "delete_sweep"
                    visible: Assistant.messages.length > 0
                    tooltip: "Empezar de nuevo"
                    onClicked: Assistant.clear()
                }
                IconButton { icon: "close"; onClicked: Shell.assistantOpen = false }
            }

            // indicador de privacidad: siempre a la vista
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 36
                radius: height / 2
                color: Theme.alpha(Theme.primary, 0.14)
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 8
                    Icon { text: "wifi_off"; size: 18; color: Theme.primary }
                    Txt {
                        Layout.fillWidth: true
                        text: "100 % local · sin red: lo que escribes no sale de este equipo"
                        font.pixelSize: Theme.textSmall
                    }
                }
            }

            // ------------------------------------------------ cuerpo
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                // estados sin conversación: Modo Juego, falta el motor, falta el modelo…
                ColumnLayout {
                    anchors.centerIn: parent
                    width: parent.width - 16
                    spacing: 12
                    visible: win.phase !== "chat"

                    Icon {
                        Layout.alignment: Qt.AlignHCenter
                        size: 40
                        color: Theme.fgMuted
                        text: win.phase === "juego" ? "sports_esports"
                            : win.phase === "motor" ? "download"
                            : win.phase === "modelo" ? "neurology" : "hourglass_top"
                    }
                    Txt {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: Theme.textLarge
                        font.weight: Font.DemiBold
                        text: win.phase === "juego" ? "En pausa durante el Modo Juego"
                            : win.phase === "cargando" ? "Revisando tu equipo…"
                            : win.phase === "motor" ? "Falta el motor de IA"
                            : win.phase === "iniciando" ? "Iniciando el motor…"
                            : Assistant.pulling !== "" ? "Descargando " + Assistant.pulling : "Elige un modelo"
                    }
                    Txt {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        maximumLineCount: 6
                        color: Theme.fgMuted
                        text: win.phase === "juego" ? "El asistente se apaga mientras juegas para dejarle toda la memoria al juego. Vuelve al salir del Modo Juego."
                            : win.phase === "motor" ? "Se instala una sola vez (" + (Assistant.enginePkg || "ollama") + ", con internet). Después todo funciona sin conexión."
                            : win.phase === "modelo" && Assistant.pulling === "" ? (Assistant.recModel === "ninguno" ? Assistant.recWhy
                                : "Recomendado para tu equipo (" + Assistant.ramGb + " GB de memoria): " + Assistant.recModel + ", unos " + Assistant.recSize + " GB. " + Assistant.recWhy)
                            : win.phase === "modelo" ? Assistant.pullText
                            : ""
                    }
                    // progreso de la descarga
                    Rectangle {
                        Layout.fillWidth: true
                        visible: Assistant.pulling !== ""
                        implicitHeight: 8
                        radius: 4
                        color: Theme.surfaceHigh
                        Rectangle {
                            width: parent.width * Assistant.pullProgress
                            height: parent.height
                            radius: 4
                            color: Theme.primary
                            Behavior on width { NumberAnimation { duration: Theme.anim } }
                        }
                    }
                    Txt {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        visible: win.phase === "motor" && Assistant.installText !== ""
                        text: Assistant.installText
                        color: Theme.fgMuted
                        font.pixelSize: Theme.textSmall
                    }
                    PillButton {
                        Layout.alignment: Qt.AlignHCenter
                        visible: win.phase === "motor"
                        enabled_: !Assistant.installing
                        strong: true
                        icon: "download"
                        text: Assistant.installing ? "Instalando…" : "Instalar el motor"
                        onClicked: Assistant.installEngine()
                    }
                    PillButton {
                        Layout.alignment: Qt.AlignHCenter
                        visible: win.phase === "modelo" && Assistant.pulling === "" && Assistant.recModel !== "ninguno"
                        strong: true
                        icon: "download"
                        text: "Descargar " + Assistant.recModel
                        onClicked: Assistant.pull(Assistant.recModel)
                    }
                    PillButton {
                        Layout.alignment: Qt.AlignHCenter
                        visible: Assistant.pulling !== ""
                        icon: "close"
                        text: "Cancelar"
                        onClicked: Assistant.cancelPull()
                    }
                }

                // conversación vacía: una pista de qué preguntar (fuera del ListView: como encabezado
                // entraba en bucle con el alto del contenido)
                Txt {
                    anchors { top: parent.top; left: parent.left; right: parent.right }
                    visible: win.phase === "chat" && Assistant.messages.length === 0
                    wrapMode: Text.WordWrap
                    maximumLineCount: 4
                    color: Theme.fgMuted
                    text: "Pregúntame cómo hacer algo en RanitaxOS, pídeme que explique un error o que resuma un texto. Puedo equivocarme: revisa los comandos antes de ejecutarlos."
                }

                // conversación
                ListView {
                    id: list
                    anchors.fill: parent
                    visible: win.phase === "chat"
                    clip: true
                    spacing: 8
                    model: Assistant.messages
                    boundsBehavior: Flickable.StopAtBounds
                    onCountChanged: Qt.callLater(positionViewAtEnd)
                    onContentHeightChanged: if (Assistant.busy) positionViewAtEnd()

                    delegate: Item {
                        id: msg
                        required property var modelData
                        readonly property bool mine: modelData.role === "user"
                        readonly property real maxText: list.width * 0.86 - 24
                        width: list.width
                        height: bubble.height

                        // ancho natural del texto (la línea más larga) para que las burbujas cortas sean cortas
                        Txt {
                            id: measure
                            visible: false
                            text: body.text
                            textFormat: Text.PlainText
                        }
                        Rectangle {
                            id: bubble
                            anchors.right: msg.mine ? parent.right : undefined
                            anchors.left: msg.mine ? undefined : parent.left
                            width: body.width + 24
                            height: body.implicitHeight + 16
                            radius: Theme.radius
                            color: msg.mine ? Theme.primaryContainer : Theme.surfaceHigh
                            // TextEdit de solo lectura: permite seleccionar y copiar la respuesta
                            TextEdit {
                                id: body
                                x: 12
                                y: 8
                                width: Math.min(msg.maxText, Math.ceil(measure.implicitWidth) + 1)
                                readOnly: true
                                selectByMouse: true
                                wrapMode: TextEdit.Wrap
                                textFormat: TextEdit.PlainText
                                font.family: Theme.font
                                font.pixelSize: Theme.textNormal
                                color: msg.mine ? Theme.primaryContainerFg : Theme.fg
                                selectionColor: Theme.primary
                                selectedTextColor: Theme.primaryFg
                                text: msg.modelData.content !== "" ? msg.modelData.content : "…"
                            }
                        }
                    }
                }
            }

            // error del motor
            Txt {
                Layout.fillWidth: true
                visible: Assistant.error !== ""
                text: Assistant.error
                color: Theme.error
                wrapMode: Text.WordWrap
                maximumLineCount: 3
                font.pixelSize: Theme.textSmall
            }

            // ------------------------------------------------ entrada
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 44
                radius: height / 2
                color: Theme.surfaceHigh
                opacity: win.phase === "chat" ? 1 : 0.45
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 4
                    spacing: 8
                    TextInput {
                        id: input
                        Layout.fillWidth: true
                        enabled: win.phase === "chat"
                        font.family: Theme.font
                        font.pixelSize: Theme.textNormal
                        color: Theme.fg
                        selectionColor: Theme.primary
                        selectedTextColor: Theme.primaryFg
                        clip: true
                        verticalAlignment: TextInput.AlignVCenter
                        onAccepted: {
                            if (Assistant.busy) return;
                            Assistant.send(text);
                            text = "";
                        }
                        Keys.onEscapePressed: Shell.assistantOpen = false
                        Txt {
                            anchors.fill: parent
                            visible: input.text === ""
                            text: "Escribe tu pregunta…"
                            color: Theme.fgMuted
                        }
                    }
                    IconButton {
                        icon: Assistant.busy ? "stop" : "arrow_upward"
                        active: Assistant.busy || input.text.trim() !== ""
                        tooltip: Assistant.busy ? "Detener" : "Enviar"
                        onClicked: {
                            if (Assistant.busy) { Assistant.stop(); return; }
                            Assistant.send(input.text);
                            input.text = "";
                        }
                    }
                }
            }
        }
    }
}
