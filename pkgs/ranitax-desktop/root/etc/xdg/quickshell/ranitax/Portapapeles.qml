// RanitaxOS: historial del portapapeles (Super+V), como el de Windows 11. Lo guarda cliphist.
// Escribe para filtrar, flechas para elegir, Enter (o clic) para copiar y cerrar, Supr para borrar uno.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

Capa {
    id: porta
    nombre: "portapapeles"
    atenuado: 0.25

    property var entradas: []   // [{ id, texto }]
    property string consulta: ""
    readonly property var filtradas: {
        const q = consulta.trim().toLowerCase();
        return q ? entradas.filter(e => e.texto.toLowerCase().indexOf(q) >= 0) : entradas;
    }

    function esImagen(t) {
        return /^\[\[ binary data .*(png|jpe?g|webp|bmp|gif)/i.test(t);
    }

    function copiar(e) {
        if (!e)
            return;
        Quickshell.execDetached(["sh", "-c", "printf '%s\\t%s' \"$1\" \"$2\" | cliphist decode | wl-copy", "sh", e.id, e.texto]);
        Estado.portapapeles = false;
    }

    function borrar(e) {
        if (!e)
            return;
        Quickshell.execDetached(["sh", "-c", "printf '%s\\t%s' \"$1\" \"$2\" | cliphist delete", "sh", e.id, e.texto]);
        entradas = entradas.filter(x => x.id !== e.id);
    }

    onAbiertaChanged: {
        if (abierta) {
            buscador.text = "";
            lista.currentIndex = 0;
            leer.running = true;
            buscador.forceActiveFocus();
        }
    }

    Process {
        id: leer
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const r = [];
                for (const l of this.text.split("\n")) {
                    const i = l.indexOf("\t");
                    if (i > 0)
                        r.push({ id: l.slice(0, i), texto: l.slice(i + 1) });
                }
                porta.entradas = r.slice(0, 200);
            }
        }
    }

    Tarjeta {
        anchors.centerIn: parent
        width: Math.min(620, porta.width - 60)
        height: Math.min(560, porta.height - 160)
        opacity: porta.progreso
        scale: 0.94 + 0.06 * porta.progreso
        radius: 26

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                Icono { text: "󰅌"; tam: 20; color: Tema.verde }
                Texto { text: "Portapapeles"; tam: 17; font.weight: Font.DemiBold; color: Tema.blanco; Layout.fillWidth: true }
                Rectangle {
                    visible: porta.entradas.length > 0
                    implicitWidth: textoVaciar.implicitWidth + 22
                    implicitHeight: 28
                    radius: 14
                    color: zonaVaciar.containsMouse ? Tema.superficie2 : Tema.superficie
                    Texto { id: textoVaciar; anchors.centerIn: parent; text: "Vaciar"; tam: 12 }
                    MouseArea {
                        id: zonaVaciar
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Quickshell.execDetached(["cliphist", "wipe"]);
                            porta.entradas = [];
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 44
                radius: 22
                color: Tema.superficie
                border.width: 2
                border.color: buscador.activeFocus ? Tema.alfa(Tema.verde, 0.7) : "transparent"

                TextInput {
                    id: buscador
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 18
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: Tema.fuente
                    font.pixelSize: 14
                    color: Tema.blanco
                    clip: true
                    onTextChanged: {
                        porta.consulta = text;
                        lista.currentIndex = 0;
                    }
                    Texto {
                        visible: !buscador.text
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Buscar en lo copiado…"
                        color: Tema.tenue
                        tam: 14
                    }
                    Keys.onPressed: ev => {
                        if (ev.key === Qt.Key_Down)
                            lista.incrementCurrentIndex();
                        else if (ev.key === Qt.Key_Up)
                            lista.decrementCurrentIndex();
                        else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter)
                            porta.copiar(porta.filtradas[lista.currentIndex]);
                        else if (ev.key === Qt.Key_Delete)
                            porta.borrar(porta.filtradas[lista.currentIndex]);
                        else if (ev.key === Qt.Key_Escape)
                            porta.cerrar();
                        else
                            return;
                        ev.accepted = true;
                    }
                }
            }

            ListView {
                id: lista
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 6
                model: porta.filtradas
                highlightMoveDuration: 120
                highlight: Rectangle {
                    radius: Tema.radioChico
                    color: Tema.alfa(Tema.verde, 0.16)
                    border.width: 1
                    border.color: Tema.alfa(Tema.verde, 0.45)
                }

                delegate: Item {
                    id: fila
                    required property var modelData
                    required property int index
                    width: lista.width
                    height: 52

                    Rectangle {
                        anchors.fill: parent
                        radius: Tema.radioChico
                        color: zonaFila.containsMouse && lista.currentIndex !== fila.index ? Tema.resalte : "transparent"
                    }
                    Icono {
                        id: tipo
                        x: 14
                        anchors.verticalCenter: parent.verticalCenter
                        text: porta.esImagen(fila.modelData.texto) ? "󰋩" : /^https?:\/\//.test(fila.modelData.texto) ? "󰌹" : "󰦨"
                        tam: 17
                        color: Tema.verde
                    }
                    Texto {
                        anchors.left: tipo.right
                        anchors.leftMargin: 12
                        anchors.right: papelera.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: porta.esImagen(fila.modelData.texto) ? "Imagen" : fila.modelData.texto.replace(/\s+/g, " ")
                        color: Tema.blanco
                        maximumLineCount: 2
                        wrapMode: Text.WrapAnywhere
                    }
                    MouseArea {
                        id: zonaFila
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: porta.copiar(fila.modelData)
                    }
                    BotonIcono {
                        id: papelera
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        icono: "󰆴"
                        tam: 15
                        implicitWidth: 30
                        implicitHeight: 30
                        opacity: zonaFila.containsMouse || encima ? 1 : 0
                        colorIcono: encima ? Tema.rojo : Tema.texto2
                        onClic: porta.borrar(fila.modelData)
                    }
                }

                Column {
                    anchors.centerIn: parent
                    visible: lista.count === 0
                    spacing: 4
                    Texto { anchors.horizontalCenter: parent.horizontalCenter; text: "🐸"; tam: 28 }
                    Texto {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: porta.entradas.length ? "Nada coincide" : "Aún no copiaste nada"
                        color: Tema.tenue
                    }
                }
            }

            Texto {
                text: "Enter copia · Supr borra · Esc cierra"
                tam: 11
                color: Tema.tenue
            }
        }
    }
}
