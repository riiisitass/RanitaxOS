//@ pragma UseQApplication
// Los íconos los elige ranitax-shell (QS_ICON_THEME) según Personalizar; sin eso, qt6ct.
//@ pragma DefaultEnv QSG_RENDER_LOOP=threaded

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import "modules"
import "modules/bar"
import "modules/launcher"
import "modules/controlcenter"
import "modules/dashboard"
import "modules/wallpapers"
import "modules/notifications"
import "modules/personalize"
import "modules/snap"
import "modules/island"
import "modules/gamemode"
import "modules/console"
import "modules/assistant"
import "modules/osd"
import "modules/session"
import "modules/welcome"
import "modules/lock"
import "modules/serpantium"
import "modules/desktop"
import "modules/updates"
import "modules/store"
import "modules/whatsnew"

// Interfaz de RanitaxOS en Quickshell (ver CREDITOS.md y LICENSE).
// Primero aparece la pantalla de carga (liviana) y el resto se carga de fondo, sin
// bloquear; cuando está todo listo, la pantalla se desvanece y aparece el escritorio.
ShellRoot {
    // Sin recarga en caliente: una actualización reemplaza los QML con la interfaz abierta y,
    // a medio reemplazo, Quickshell recargaba una configuración rota y se caía al cerrar sus ventanas.
    settings.watchFiles: false

    Splash {
        desktopReady: desktop.item !== null
        onSessionStarted: {
            Sounds.play("startup");
            // apps de inicio que no deben competir con la carga del escritorio
            // si se dijo «Más tarde» en la bienvenida, se recuerda con una notificación (no insiste más)
        }
    }

    // Carga perezosa con animación de salida: 0 RAM cuando el panel está cerrado.
    component LazyPanel: Scope {
        id: lp
        required property bool open
        default property alias comp: ld.component
        property bool keep: false
        onOpenChanged: {
            if (open) { unloadTimer.stop(); keep = true; }
            else unloadTimer.restart();
        }
        // La ventana de salida casa con la animación de cierre de los paneles (Theme.animPanel):
        // así el contenido no se descarga antes de terminar de animar. Con «animaciones: ninguna»
        // (animMult 0) se descarga de inmediato. Antes era un 380 fijo que ignoraba esa preferencia.
        Timer { id: unloadTimer; interval: Math.max(1, Theme.animPanel); onTriggered: lp.keep = false }
        LazyLoader {
            id: ld
            active: lp.open || lp.keep
            onActiveChanged: if (!active) Qt.callLater(gc)
        }
    }

    LazyLoader {
        id: desktop
        activeAsync: true
        Scope {
            Background {}
            DesktopIcons {}
            // La forma del shell: Caelestial (barra + dock) o Serpantium (píldoras arriba)
            LazyLoader {
                active: !Serp.on
                Scope { Bar {} Dock {} DashboardZone {} }
            }
            LazyLoader {
                active: Serp.on
                Scope {
                    SerpBar {} SerpPanels {} SerpLauncher {}
                    // «Dock abajo»: el mismo dock de Caelestial, con los colores de Serpantium
                    LazyLoader { active: Settings.ui.serpApps === "dock"; Dock {} }
                }
            }
            Lock {}
            Popups {}
            Osd {}
            LazyPanel { open: Shell.launcherOpen && (!Serp.on || Shell.clipboardMode); Component { Launcher {} } }
            LazyPanel { open: Shell.controlCenterOpen; Component { ControlCenter {} } }
            LazyPanel { open: Shell.ranitaxMenuOpen; Component { RanitaxMenu {} } }
            LazyPanel { open: Shell.calendarOpen; Component { CalendarPopup {} } }
            LazyPanel { open: Shell.dashboardOpen; Component { Dashboard {} } }
            LazyPanel { open: Shell.wallpapersOpen; Component { WallpaperPicker {} } }
            Personalize {}
            StoreWindow {}
            LazyPanel { open: Shell.sessionOpen; Component { SessionMenu {} } }
            LazyPanel { open: Shell.assistantOpen && Settings.ai.enabled; Component { AssistantPanel {} } }
            SnapLayouts {}
            Island {}
            GameModeFx {}
            ConsoleMode {}
            BatteryWatch {}
            OutputsWatch {}
            LazyLoader { active: !Settings.ui.welcomed || Shell.welcomeRequested; Welcome {} }
            IpcHandler {
                target: "welcome"
                function open(): void { if (Shell.welcome) Shell.welcome.show(); else Shell.welcomeRequested = true; }
                function close(): void { if (Shell.welcome) Shell.welcome.open = false; }
                function next(): void { if (Shell.welcome) Shell.welcome.step = Math.min(4, Shell.welcome.step + 1); }
                function step(n: int): void { if (Shell.welcome) Shell.welcome.step = n; }
                function shell(id: string): void { if (Shell.welcome) Serp.choose(id, Shell.welcome.lookTouched, true); }
                function pick(id: string): void { if (Shell.welcome) Shell.welcome.pick(id); }
            }
            // Novedades: una vez después de actualizar (no en una instalación nueva ni en la sesión en vivo)
            LazyLoader {
                active: Shell.whatsNewRequested || (Settings.loaded && Settings.ui.welcomed && !Shell.live
                                                    && (Settings.ui.lastVersion ?? "") !== Shell.novedades)
                WhatsNew {}
            }
            // el aviso de reinicio solo existe cuando hace falta reiniciar
            LazyLoader { active: Updates.rebootNeeded; RebootPrompt {} }
            // actualizador gráfico con registro en vivo (0 MB RAM cerrado)
            LazyPanel { open: Updates.dialogOpen; Component { UpdateDialog {} } }
        }
    }
}
