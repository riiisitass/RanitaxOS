import QtQuick
import Quickshell

// Monitores que se recuerdan: cuando cambian la resolución, la posición o la escala (con nwg-displays, hyprctl…),
// se guardan con ranitax-monitores y hyprland.lua los vuelve a poner al iniciar sesión.
// Idea tomada de Quantum Linux 2.0 (GPL-3.0-or-later, ver CREDITOS.md).
Item {
    id: root
    readonly property string key: Quickshell.screens.map(s => s.name + ":" + s.width + "x" + s.height + "@" + s.x + "," + s.y).join(";")
    property string saved: ""
    Component.onCompleted: saved = key           // lo que hay al iniciar no se vuelve a guardar
    onKeyChanged: if (saved !== "") debounce.restart()
    Timer {
        id: debounce
        interval: 4000                            // espera a que termine de cambiar (y a que se confirme)
        onTriggered: if (root.key !== root.saved) { root.saved = root.key; Quickshell.execDetached(["ranitax-monitores", "guardar"]); }
    }
}
