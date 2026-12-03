//@ pragma UseQApplication
//@ pragma IconTheme WhiteSur-green-dark
// RanitaxOS "Charca": la interfaz del escritorio, hecha con Quickshell. La arranca ranitax-shell.
// Por pantalla: fondo, barra y dock. Una vez: paneles (lanzador, centro de control, apagado, atajos,
// fondos, portapapeles, bienvenida), notificaciones emergentes y los atajos/IPC que los abren.
import QtQuick
import Quickshell

ShellRoot {
    Variants {
        model: Quickshell.screens

        Scope {
            id: porPantalla
            required property var modelData

            Fondo { pantalla: porPantalla.modelData }
            Barra { pantalla: porPantalla.modelData }
            Dock { pantalla: porPantalla.modelData }
        }
    }

    Emergentes {}
    Lanzador {}
    Centro {}
    Energia {}
    Atajos {}
    Fondos {}
    Portapapeles {}
    Bienvenida {}
    Controles {}
}
