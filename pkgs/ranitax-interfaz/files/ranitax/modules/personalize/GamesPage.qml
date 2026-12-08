import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// Juegos: el Modo consola (modules/console) y cómo se lanzan los juegos desde él.
// Apagado, la consola no existe: ni su capa ni el lector del mando corren.
ColumnLayout {
    id: page
    spacing: 16

    Group {
        title: "Modo consola"
        help: "Tus juegos de Steam, Lutris, Heroic y los nativos en una pantalla grande, manejable con el mando. Al salir, el escritorio queda como estaba."
        icon: "stadia_controller"

        OptionRow {
            title: "Activar el Modo consola"; icon: "power_settings_new"
            help: "Aparece en el menú Ranitax. Apagado no gasta memoria ni procesador."
            Toggle { checked: Settings.gaming.consoleMode; onToggled: c => Settings.set("gaming", "consoleMode", c) }
        }
        OptionRow {
            enabled: Settings.gaming.consoleMode
            title: "El botón central del mando abre la consola"; icon: "sports_esports"
            help: "Escucha solo ese botón mientras la consola está cerrada. Dentro de un juego a pantalla completa no la abre (ahí el botón es de Steam)."
            Toggle { checked: Settings.gaming.guideOpens; onToggled: c => Settings.set("gaming", "guideOpens", c) }
        }
        OptionRow {
            enabled: Settings.gaming.consoleMode
            title: "Contador de FPS y temperaturas"; icon: "speed"
            help: "Usa MangoHud en los juegos que abras desde la consola. Hay que tenerlo instalado (está en la Tienda)."
            Toggle { checked: Settings.gaming.mangohud; onToggled: c => Settings.set("gaming", "mangohud", c) }
        }
        OptionRow {
            enabled: Settings.gaming.consoleMode
            title: "Juegos nativos dentro de gamescope"; icon: "fit_screen"
            help: "Abre los juegos nativos en gamescope a pantalla completa: escala mejor en pantallas grandes. Steam, Lutris y Heroic usan sus propios ajustes."
            Toggle { checked: Settings.gaming.gamescope; onToggled: c => Settings.set("gaming", "gamescope", c) }
        }
        PillButton {
            Layout.topMargin: 4
            visible: Settings.gaming.consoleMode
            icon: "play_arrow"
            text: "Abrir el Modo consola"
            strong: true
            onClicked: Shell.enterConsole()
        }
    }
}
