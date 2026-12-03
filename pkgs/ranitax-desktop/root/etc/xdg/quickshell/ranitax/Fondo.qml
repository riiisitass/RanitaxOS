// RanitaxOS: fondo de pantalla (capa de fondo). Lee la imagen de ~/.config/hypr/hyprpaper.conf (la escribe
// el selector de fondos) y hace un fundido suave al cambiarla. No depende de hyprpaper, que falla en algunas VMs.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: fondo

    property var pantalla
    property string actual: ""
    property bool usandoA: true

    screen: pantalla
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: Tema.fondo
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "ranitax-fondo"

    function elegir(texto) {
        const m = /^\s*path\s*=\s*(.+?)\s*$/m.exec(texto || "");
        const ruta = m ? m[1] : "/usr/share/backgrounds/ranitax/charca.png";
        if (ruta === actual)
            return;
        actual = ruta;
        // Fundido cruzado: la imagen nueva entra en la capa que no se ve.
        if (usandoA)
            b.source = "file://" + ruta;
        else
            a.source = "file://" + ruta;
        usandoA = !usandoA;
    }

    FileView {
        id: conf
        path: Estado.inicio + "/.config/hypr/hyprpaper.conf"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: fondo.elegir(text())
        onLoadFailed: fondo.elegir("")
    }

    Image {
        id: a
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize: Qt.size(fondo.width, fondo.height)
        opacity: fondo.usandoA && status === Image.Ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 700; easing.type: Easing.InOutQuad } }
    }
    Image {
        id: b
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize: Qt.size(fondo.width, fondo.height)
        opacity: !fondo.usandoA && status === Image.Ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 700; easing.type: Easing.InOutQuad } }
    }
}
