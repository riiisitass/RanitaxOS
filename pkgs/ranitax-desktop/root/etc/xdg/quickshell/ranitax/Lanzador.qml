// RanitaxOS: lanzador de aplicaciones (Super). Cuadrícula de íconos con búsqueda al escribir, categorías
// y navegación con el teclado (flechas, Tab para la categoría, Enter abre, Esc cierra).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

Capa {
    id: lanzador
    nombre: "lanzador"

    property string consulta: ""
    property string categoria: "Todas"

    readonly property var categorias: [
        { n: "Todas", i: "󰀻", c: [] },
        { n: "Internet", i: "󰖟", c: ["Network", "WebBrowser", "Email", "Chat", "InstantMessaging"] },
        { n: "Juegos", i: "󰊴", c: ["Game"] },
        { n: "Multimedia", i: "󰝚", c: ["AudioVideo", "Audio", "Video", "Graphics", "Photography"] },
        { n: "Oficina", i: "󰈙", c: ["Office", "Education", "TextEditor", "Viewer"] },
        { n: "Herramientas", i: "󰖷", c: ["Utility", "Development", "FileManager", "TerminalEmulator", "Archiving"] },
        { n: "Sistema", i: "󰒓", c: ["System", "Settings", "PackageManager", "Monitor"] }
    ]

    // Herramientas técnicas que traen los paquetes y no son para el día a día (siguen en la terminal).
    readonly property var ocultas: ["calamares", "kvantummanager", "lstopo", "qt6ct", "qt5ct", "qv4l2", "qvidcap", "rofi", "rofi-theme-selector", "stoken-gui", "stoken-gui-small", "thunar-bulk-rename", "thunar-settings", "xfce4-about", "avahi-discover", "bssh", "bvnc", "nm-applet", "cmake-gui", "electron", "jconsole-java-openjdk", "jshell-java-openjdk", "org.freedesktop.IBus.Setup", "uuctl", "kitty-open", "vim", "nvim"]

    readonly property var todas: DesktopEntries.applications.values.filter(e => !e.noDisplay && ocultas.indexOf(e.id) < 0).sort((a, b) => a.name.localeCompare(b.name))

    readonly property var filtradas: {
        const q = consulta.trim().toLowerCase();
        if (!q) {
            const cat = categorias.find(c => c.n === categoria);
            if (!cat || cat.c.length === 0)
                return todas;
            return todas.filter(e => e.categories.some(c => cat.c.indexOf(c) >= 0));
        }
        // Al escribir se busca en todas: primero las que empiezan así, luego por palabra, luego descripción.
        const r = [];
        for (const e of todas) {
            const n = e.name.toLowerCase();
            const extra = ((e.genericName || "") + " " + (e.keywords || []).join(" ") + " " + (e.comment || "") + " " + e.id).toLowerCase();
            const p = n.startsWith(q) ? 0 : n.indexOf(" " + q) >= 0 ? 1 : n.indexOf(q) >= 0 ? 2 : extra.indexOf(q) >= 0 ? 3 : -1;
            if (p >= 0)
                r.push({ e: e, p: p });
        }
        return r.sort((a, b) => a.p - b.p || a.e.name.localeCompare(b.e.name)).map(x => x.e);
    }

    readonly property string saludo: {
        const h = new Date().getHours();
        return h < 6 ? "Buenas noches" : h < 13 ? "Buenos días" : h < 20 ? "Buenas tardes" : "Buenas noches";
    }

    function abrir(e) {
        if (!e)
            return;
        e.execute();
        Estado.lanzador = false;
    }

    onAbiertaChanged: {
        if (abierta) {
            consulta = "";
            buscador.text = "";
            categoria = "Todas";
            cuadricula.currentIndex = 0;
            buscador.forceActiveFocus();
        }
    }

    Tarjeta {
        id: tarjeta
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 10
        width: Math.min(900, lanzador.width - 60)
        height: Math.min(680, lanzador.height - 160)
        opacity: lanzador.progreso
        scale: 0.94 + 0.06 * lanzador.progreso
        radius: 28

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 26
            spacing: 16

            // Saludo
            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                Image {
                    source: "file:///usr/share/pixmaps/ranitax-logo.png"
                    sourceSize: Qt.size(80, 80)
                    Layout.preferredWidth: 40
                    Layout.preferredHeight: 40
                    mipmap: true
                }
                ColumnLayout {
                    spacing: 0
                    Texto {
                        text: lanzador.saludo + (Estado.usuario ? ", " + Estado.usuario : "")
                        tam: 19
                        font.weight: Font.DemiBold
                        color: Tema.blanco
                    }
                    Texto {
                        text: lanzador.todas.length + " aplicaciones · escribe para buscar"
                        color: Tema.tenue
                        tam: 12
                    }
                }
                Item { Layout.fillWidth: true }
                BotonIcono { icono: "󰒓"; ayuda: "Centro de control"; onClic: Estado.alternar("centro") }
                BotonIcono { icono: "󰌌"; ayuda: "Atajos"; onClic: Estado.alternar("atajos") }
                BotonIcono {
                    icono: "󰐥"
                    colorIcono: encima ? Tema.rojo : Tema.texto
                    onClic: Estado.alternar("energia")
                }
            }

            // Búsqueda
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 50
                radius: 25
                color: Tema.superficie
                border.width: 2
                border.color: buscador.activeFocus ? Tema.alfa(Tema.verde, 0.7) : "transparent"
                Behavior on border.color { ColorAnimation { duration: Tema.anim } }

                Icono {
                    id: lupa
                    anchors.left: parent.left
                    anchors.leftMargin: 18
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰍉"
                    tam: 20
                    color: Tema.verde
                }
                TextInput {
                    id: buscador
                    anchors.left: lupa.right
                    anchors.leftMargin: 12
                    anchors.right: parent.right
                    anchors.rightMargin: 18
                    anchors.verticalCenter: parent.verticalCenter
                    font.family: Tema.fuente
                    font.pixelSize: 16
                    color: Tema.blanco
                    selectionColor: Tema.verdeOscuro
                    selectedTextColor: Tema.blanco
                    clip: true
                    onTextChanged: {
                        lanzador.consulta = text;
                        cuadricula.currentIndex = 0;
                    }

                    Texto {
                        visible: !buscador.text
                        text: "Buscar aplicaciones…"
                        color: Tema.tenue
                        tam: 16
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Keys.onPressed: ev => {
                        const k = ev.key;
                        if (k === Qt.Key_Down) {
                            cuadricula.moveCurrentIndexDown();
                        } else if (k === Qt.Key_Up) {
                            cuadricula.moveCurrentIndexUp();
                        } else if (k === Qt.Key_Right && (!text || cursorPosition === text.length)) {
                            cuadricula.moveCurrentIndexRight();
                        } else if (k === Qt.Key_Left && (!text || cursorPosition === 0)) {
                            cuadricula.moveCurrentIndexLeft();
                        } else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
                            lanzador.abrir(lanzador.filtradas[cuadricula.currentIndex]);
                        } else if (k === Qt.Key_Tab || k === Qt.Key_Backtab) {
                            const n = lanzador.categorias.length;
                            let i = lanzador.categorias.findIndex(c => c.n === lanzador.categoria);
                            i = (i + (k === Qt.Key_Tab ? 1 : n - 1)) % n;
                            lanzador.categoria = lanzador.categorias[i].n;
                            cuadricula.currentIndex = 0;
                        } else if (k === Qt.Key_Escape) {
                            lanzador.cerrar();
                        } else {
                            return;
                        }
                        ev.accepted = true;
                    }
                }
            }

            // Categorías
            // En pantallas angostas las categorías se desplazan de lado.
            ListView {
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                visible: !lanzador.consulta
                orientation: ListView.Horizontal
                spacing: 8
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: lanzador.categorias
                delegate: Rectangle {
                        required property var modelData
                        readonly property bool elegida: lanzador.categoria === modelData.n
                        width: filaCat.implicitWidth + 26
                        height: 34
                        radius: 17
                        color: elegida ? Tema.verde : zonaCat.containsMouse ? Tema.superficie2 : Tema.superficie
                        Behavior on color { ColorAnimation { duration: Tema.anim } }
                        Row {
                            id: filaCat
                            anchors.centerIn: parent
                            spacing: 7
                            Icono { text: modelData.i; tam: 15; color: elegida ? Tema.fondo : Tema.verde }
                            Texto { text: modelData.n; tam: 13; color: elegida ? Tema.fondo : Tema.texto; font.weight: elegida ? Font.DemiBold : Font.Normal }
                        }
                        MouseArea {
                            id: zonaCat
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                lanzador.categoria = modelData.n;
                                cuadricula.currentIndex = 0;
                                buscador.forceActiveFocus();
                            }
                        }
                    }
            }

            // Cuadrícula
            GridView {
                id: cuadricula
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: lanzador.filtradas
                readonly property int columnas: Math.max(1, Math.floor(width / 124))
                cellWidth: Math.floor(width / columnas)
                cellHeight: 124
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: 140
                keyNavigationWraps: true

                highlight: Rectangle {
                    radius: Tema.radioMedio
                    color: Tema.alfa(Tema.verde, 0.16)
                    border.width: 1
                    border.color: Tema.alfa(Tema.verde, 0.45)
                }

                delegate: Item {
                    id: app
                    required property var modelData
                    required property int index
                    width: cuadricula.cellWidth
                    height: cuadricula.cellHeight

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 4
                        radius: Tema.radioMedio
                        color: zonaApp.containsMouse && cuadricula.currentIndex !== app.index ? Tema.resalte : "transparent"
                    }
                    ColumnLayout {
                        anchors.centerIn: parent
                        width: parent.width - 16
                        spacing: 8
                        IconImage {
                            Layout.alignment: Qt.AlignHCenter
                            implicitSize: 54
                            source: Quickshell.iconPath(app.modelData.icon, "application-x-executable")
                            scale: zonaApp.containsMouse ? 1.1 : 1
                            Behavior on scale { NumberAnimation { duration: Tema.anim; easing.type: Easing.OutBack } }
                        }
                        Texto {
                            Layout.fillWidth: true
                            text: app.modelData.name
                            tam: 12
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                        }
                    }
                    MouseArea {
                        id: zonaApp
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: lanzador.abrir(app.modelData)
                    }
                }

                Texto {
                    anchors.centerIn: parent
                    visible: cuadricula.count === 0
                    text: "🐸 No encontré «" + lanzador.consulta + "»"
                    color: Tema.tenue
                    tam: 15
                }
            }
        }
    }
}
