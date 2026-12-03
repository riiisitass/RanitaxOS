// RanitaxOS: cómo se abren los paneles desde fuera.
//  - Atajos globales de Hyprland (hyprland.lua: hl.dsp.global("ranitax:<nombre>")): respuesta inmediata.
//  - IPC para los scripts:  qs -c ranitax ipc call <nombre> alternar
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Scope {
    IpcHandler {
        target: "lanzador"
        function alternar(): void { Estado.alternar("lanzador"); }
    }
    IpcHandler {
        target: "centro"
        function alternar(): void { Estado.alternar("centro"); }
    }
    IpcHandler {
        target: "energia"
        function alternar(): void { Estado.alternar("energia"); }
    }
    IpcHandler {
        target: "atajos"
        function alternar(): void { Estado.alternar("atajos"); }
    }
    IpcHandler {
        target: "fondos"
        function alternar(): void { Estado.alternar("fondos"); }
    }
    IpcHandler {
        target: "portapapeles"
        function alternar(): void { Estado.alternar("portapapeles"); }
    }
    IpcHandler {
        target: "bienvenida"
        function alternar(): void { Estado.alternar("bienvenida"); }
    }
    IpcHandler {
        target: "notificaciones"
        function noMolestar(): void { Notifs.noMolestar = !Notifs.noMolestar; }
        function borrar(): void { Notifs.borrarTodo(); }
    }

    GlobalShortcut { appid: "ranitax"; name: "lanzador"; description: "Lanzador de aplicaciones"; onPressed: Estado.alternar("lanzador") }
    GlobalShortcut { appid: "ranitax"; name: "centro"; description: "Centro de control"; onPressed: Estado.alternar("centro") }
    GlobalShortcut { appid: "ranitax"; name: "energia"; description: "Menú de apagado"; onPressed: Estado.alternar("energia") }
    GlobalShortcut { appid: "ranitax"; name: "atajos"; description: "Atajos de teclado"; onPressed: Estado.alternar("atajos") }
    GlobalShortcut { appid: "ranitax"; name: "portapapeles"; description: "Historial del portapapeles"; onPressed: Estado.alternar("portapapeles") }
    GlobalShortcut { appid: "ranitax"; name: "fondos"; description: "Fondo de pantalla"; onPressed: Estado.alternar("fondos") }
}
