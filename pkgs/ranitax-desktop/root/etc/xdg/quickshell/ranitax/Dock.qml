// RanitaxOS: dock inferior (como Ubuntu o macOS). Apps fijadas + las abiertas que no lo están,
// punto bajo las abiertas (cápsula verde en la que tiene el foco), lupa al pasar el ratón y nombre encima.
// Clic: abre la app o, si ya está abierta, la trae (otro clic pasa a su siguiente ventana).
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets

PanelWindow {
    id: dock

    property var pantalla
    // Fijadas por defecto (id del .desktop). Las que no estén instaladas no salen.
    readonly property var fijadas: ["thunar", "kitty", "librewolf", "steam", "net.lutris.Lutris", "org.gnome.Software", "org.gnome.TextEditor"]

    readonly property var ventanas: ToplevelManager.toplevels.values

    function coincide(entrada, appId) {
        if (!entrada || !appId)
            return false;
        const a = appId.toLowerCase();
        return entrada.id.toLowerCase() === a || (entrada.startupClass || "").toLowerCase() === a || entrada.id.toLowerCase().endsWith("." + a);
    }

    readonly property var elementos: {
        // Se lee applications para que la lista se rehaga cuando terminan de cargarse los .desktop.
        const cargadas = DesktopEntries.applications.values.length;
        const lista = [];
        for (const id of fijadas) {
            const e = DesktopEntries.byId(id);
            if (e)
                lista.push({ entrada: e, appId: "" });
        }
        // Abiertas sin fijar, una vez por app
        const vistos = [];
        for (const v of ventanas) {
            const id = v.appId || "";
            if (!id || vistos.indexOf(id) >= 0)
                continue;
            if (lista.some(x => coincide(x.entrada, id)))
                continue;
            vistos.push(id);
            lista.push({ entrada: DesktopEntries.heuristicLookup(id), appId: id });
        }
        return lista;
    }

    screen: pantalla
    anchors {
        bottom: true
        left: true
        right: true
    }
    implicitHeight: 118
    exclusiveZone: 74
    color: "transparent"
    WlrLayershell.namespace: "ranitax-dock"
    mask: Region { item: caja }

    Rectangle {
        id: caja
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8
        anchors.horizontalCenter: parent.horizontalCenter
        height: 62
        width: fila.implicitWidth + 20
        radius: Tema.radio
        color: Tema.vidrio
        border.width: 1
        border.color: Tema.borde

        Behavior on width { NumberAnimation { duration: Tema.anim; easing.type: Easing.OutCubic } }

        Row {
            id: fila
            anchors.centerIn: parent
            spacing: 6

            Repeater {
                model: dock.elementos

                Item {
                    id: celda
                    required property var modelData
                    readonly property var entrada: modelData.entrada
                    readonly property var suyas: dock.ventanas.filter(v => modelData.appId ? v.appId === modelData.appId : dock.coincide(entrada, v.appId))
                    readonly property bool enfocada: suyas.some(v => v.activated)

                    width: 50
                    height: 50

                    IconImage {
                        id: imagen
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: zona.containsMouse ? -10 : 2
                        implicitSize: 42
                        scale: zona.pressed ? 1.05 : zona.containsMouse ? 1.22 : 1
                        source: Quickshell.iconPath(celda.entrada ? celda.entrada.icon : celda.modelData.appId, "application-x-executable")
                        Behavior on y { NumberAnimation { duration: Tema.anim; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: Tema.anim; easing.type: Easing.OutBack } }
                    }

                    // Indicador de abierta / enfocada
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: -4
                        height: 4
                        radius: 2
                        width: celda.enfocada ? 16 : 5
                        visible: celda.suyas.length > 0
                        color: celda.enfocada ? Tema.verde : Tema.texto2
                        Behavior on width { NumberAnimation { duration: Tema.anim; easing.type: Easing.OutCubic } }
                    }

                    // Nombre encima al pasar el ratón
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: -48
                        width: etiqueta.implicitWidth + 20
                        height: 28
                        radius: 14
                        color: Tema.vidrioFuerte
                        border.width: 1
                        border.color: Tema.borde
                        opacity: zona.containsMouse ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Tema.anim } }

                        Texto {
                            id: etiqueta
                            anchors.centerIn: parent
                            text: celda.entrada ? celda.entrada.name : celda.modelData.appId
                            tam: 12
                        }
                    }

                    MouseArea {
                        id: zona
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        onClicked: m => {
                            const vs = celda.suyas;
                            if (m.button === Qt.MiddleButton || vs.length === 0) {
                                if (celda.entrada)
                                    celda.entrada.execute();
                                return;
                            }
                            // Ya abierta: la trae; si ya tiene el foco, pasa a su siguiente ventana.
                            let i = vs.findIndex(v => v.activated);
                            vs[(i + 1) % vs.length].activate();
                        }
                    }
                }
            }

            // Separador y botón de todas las apps
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: 34
                color: Tema.borde
            }
            Item {
                width: 50
                height: 50

                Rectangle {
                    anchors.centerIn: parent
                    width: 42
                    height: 42
                    radius: 14
                    scale: zonaApps.containsMouse ? 1.12 : 1
                    color: Estado.lanzador ? Tema.verde : zonaApps.containsMouse ? Tema.superficie2 : Tema.superficie
                    Behavior on scale { NumberAnimation { duration: Tema.anim; easing.type: Easing.OutBack } }
                    Behavior on color { ColorAnimation { duration: Tema.anim } }

                    Icono {
                        anchors.centerIn: parent
                        text: "󰀻"
                        tam: 22
                        color: Estado.lanzador ? Tema.fondo : Tema.verde
                    }
                }
                MouseArea {
                    id: zonaApps
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Estado.alternar("lanzador")
                }
            }
        }
    }
}
