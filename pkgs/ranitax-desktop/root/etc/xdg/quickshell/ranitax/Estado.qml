pragma Singleton
// RanitaxOS: qué panel está abierto (solo uno a la vez) y datos compartidos.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Singleton {
    id: estado

    property bool lanzador: false
    property bool centro: false
    property bool energia: false
    property bool atajos: false
    property bool fondos: false
    property bool portapapeles: false
    property bool bienvenida: false

    // En el USB en vivo se muestra "Instalar RanitaxOS".
    property bool enVivo: false

    readonly property string usuario: Quickshell.env("USER") || ""
    readonly property string inicio: Quickshell.env("HOME") || ""

    // Pantalla con el foco: ahí se abren los paneles.
    readonly property var pantalla: {
        const m = Hyprland.focusedMonitor;
        const ps = Quickshell.screens;
        for (let i = 0; i < ps.length; i++)
            if (m && ps[i].name === m.name)
                return ps[i];
        return ps.length > 0 ? ps[0] : null;
    }

    function cerrarTodo() {
        lanzador = false;
        centro = false;
        energia = false;
        atajos = false;
        fondos = false;
        portapapeles = false;
    }

    // Abre el panel pedido y cierra los demás; si ya estaba abierto, lo cierra.
    function alternar(nombre) {
        const abrir = !estado[nombre];
        cerrarTodo();
        estado[nombre] = abrir;
    }

    function ejecutar(cmd) {
        Quickshell.execDetached(["sh", "-c", cmd]);
    }

    function terminal(titulo, cmd) {
        ejecutar("kitty --title '" + titulo + "' -e bash -c '" + cmd + "; echo; read -rp \"Pulsa Enter para cerrar…\"'");
    }

    Process {
        running: true
        command: ["test", "-d", "/run/archiso"]
        onExited: code => estado.enVivo = code === 0
    }
}
