// RanitaxOS: base de los paneles que se abren encima de todo (lanzador, centro de control, apagado, atajos,
// fondos). Oscurece el fondo con un fundido, se cierra con Esc o con un clic fuera y anima la entrada/salida.
// "nombre" es la propiedad de Estado que lo abre (Estado.lanzador, Estado.centro…) y el namespace de la capa.
import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: capa

    property string nombre
    property real atenuado: 0.45
    readonly property bool abierta: Estado[nombre] === true
    property real progreso: abierta ? 1 : 0
    default property alias contenido: raiz.data

    function cerrar() {
        Estado[nombre] = false;
    }

    // Se abre en la pantalla con el foco y no se mueve mientras está abierta.
    screen: Estado.pantalla
    onAbiertaChanged: {
        if (abierta) {
            screen = Estado.pantalla;
            raiz.forceActiveFocus();
        }
    }

    visible: abierta || progreso > 0.01
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: abierta ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "ranitax-" + nombre

    Behavior on progreso { NumberAnimation { duration: Tema.animLarga; easing.type: Easing.OutCubic } }

    Rectangle {
        anchors.fill: parent
        color: Tema.fondo
        opacity: capa.atenuado * capa.progreso
    }
    MouseArea {
        anchors.fill: parent
        onClicked: capa.cerrar()
    }

    FocusScope {
        id: raiz
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: capa.cerrar()
    }
}
