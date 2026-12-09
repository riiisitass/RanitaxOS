pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

// Estado de la interfaz (qué panel está abierto). Los atajos de teclado de
// Hyprland llaman a: qs -c ranitax ipc call shell <función>
Singleton {
    id: root

    property bool launcherOpen: false
    property bool clipboardMode: false
    property bool controlCenterOpen: false
    property bool sessionOpen: false
    property bool dashboardOpen: false
    // abierto al pasar el mouse por el borde de arriba: se cierra solo al salir
    property bool dashboardHover: false
    property bool dashboardZoneHovered: false
    property bool wallpapersOpen: false
    property bool personalizeOpen: false
    property bool storeOpen: false
    property bool ranitaxMenuOpen: false
    property bool calendarOpen: false          // desplegable de la fecha (barra de arriba)
    property bool assistantOpen: false         // asistente con IA local (modules/assistant)
    property string calendarAnchor: "right"    // dónde nace el desplegable: "center" (reloj central) o "right"
    property bool gameMode: false
    // Modo consola (modules/console): la capa a la vista y la sesión (sigue mientras se juega con la capa oculta)
    property bool consoleOpen: false
    property bool consoleSession: false
    property bool _gameBeforeConsole: false
    property int _preGamePower: -1
    // El centro de control mostrando la lista de redes Wi-Fi
    property bool wifiPage: false
    signal lockRequested
    signal lockPreviewRequested
    // Sesión en vivo (USB): liveuser no tiene contraseña, así que un bloqueo real la dejaría encerrada.
    // Ahí «Bloquear» muestra solo la vista previa (se cierra con Esc).
    readonly property bool live: Quickshell.env("USER") === "liveuser" || liveCheck.found
    Process {
        id: liveCheck
        property bool found: false
        running: true
        command: ["test", "-d", "/run/archiso"]
        onExited: code => found = code === 0
    }
    // Diseño estilo macOS (estilo «Muelle», o barra de menú pegada arriba con los botones de ventana a la izquierda):
    // la esquina de arriba a la izquierda es solo el menú del sistema Ranitax; las apps se abren desde el Dock,
    // Super o Ctrl + Esc.
    readonly property bool macLayout: !Serp.on && (Settings.ui.style === "muelle"
        || (Settings.layout.style === "split" && !Settings.layout.topBar.floating && Settings.windows.buttonsLeft
            && Settings.dock.position !== "top"))
    // Personalizar se oculta un momento al aplicar un fondo o un estilo, para ver la animación del cambio
    property bool wallpaperPeek: false
    function peekWallpaper(): void { wallpaperPeek = true; peekTimer.restart(); }
    Timer { id: peekTimer; interval: 1200; onTriggered: root.wallpaperPeek = false }
    // Búsqueda pendiente para Ranitax Store (la deja el lanzador al no encontrar una app instalada)
    property string storeQuery: ""
    signal snapRequested                    // diseños de ventanas (modules/snap)
    // La bienvenida solo se carga si falta completarla o si alguien la pide (ahorra memoria)
    property bool welcomeRequested: false
    property var welcome: null              // la bienvenida cargada (para el IPC de shell.qml)
    // Novedades (modules/whatsnew): versión de las notas actuales. Sube este valor al agregar notas nuevas: la ventana
    // sale una vez a quien ya usaba RanitaxOS (en una instalación nueva la bienvenida la marca como vista).
    readonly property string novedades: "2026.12"
    property bool whatsNewRequested: false
    property var whatsNew: null
    // colores de la carátula de lo que suena (los pone la isla); vacío = paleta del estilo
    property var musicColors: []
    function tint(i: int, fallback: color): color { return musicColors.length ? musicColors[i % musicColors.length] : fallback; }
    property bool locked: false             // lo marca Lock.qml (pausa el fondo animado)
    // pantallas donde la isla muestra la hora ahora (en reposo): ahí la barra no la repite
    property var islandClock: ({})
    function setIslandClock(screen: string, on: bool): void {
        if (!screen) return;
        if (!!islandClock[screen] === on) return;
        const m = Object.assign({}, islandClock);
        if (on) m[screen] = true;
        else delete m[screen];
        islandClock = m;
    }

    // pantallas donde la barra de arriba está escondida por una ventana maximizada (la isla se esconde con ella)
    property var topHidden: ({})
    function setTopHidden(screen: string, on: bool): void {
        if (!screen || !!topHidden[screen] === on) return;
        const m = Object.assign({}, topHidden);
        if (on) m[screen] = true;
        else delete m[screen];
        topHidden = m;
    }

    // Monitor principal (settings.json display.primary; si está vacío o desconectado, la primera pantalla)
    readonly property string primaryScreenName: {
        const want = Settings.display?.primary ?? "";
        const list = Quickshell.screens;
        if (want && list.some(s => s.name === want)) return want;
        return list.length ? list[0].name : "";
    }
    function isPrimaryScreen(scr): bool {
        return !!scr && scr.name === primaryScreenName;
    }
    function showChromeOn(scr): bool {
        return !(Settings.display?.primaryOnly ?? false) || isPrimaryScreen(scr);
    }
    function desktopMediaVisibleOn(scr): bool {
        if (!scr || !isPrimaryScreen(scr) || !Settings.appearance.hideTopMediaWithWidget) return false;
        const ws = Settings.appearance.desktopWidgets ?? [];
        return ws.some(o => o.type === "media") && !Wm.hasVisibleOn(scr);
    }
    function desktopClockVisibleOn(scr): bool {
        if (!scr || !isPrimaryScreen(scr)) return false;
        if (!Settings.appearance.hideTopClockWithWidget) return false;
        const ws = Settings.appearance.desktopWidgets ?? [];
        return ws.some(o => o.type === "clock") && !Wm.hasVisibleOn(scr);
    }

    function closeAll(): void {
        launcherOpen = false;
        controlCenterOpen = false;
        sessionOpen = false;
        dashboardOpen = false;
        wallpapersOpen = false;
        ranitaxMenuOpen = false;
        calendarOpen = false;
        assistantOpen = false;
        wifiPage = false;
        Serp.panel = "";
    }

    function toggleLauncher(clipboard: bool): void {
        const opening = !launcherOpen || clipboardMode !== clipboard;
        closeAll();
        clipboardMode = clipboard;
        launcherOpen = opening;
    }

    // Asistente con IA local: solo si está encendido en Personalizar → Asistente
    function toggleAssistant(): void {
        if (!Settings.ai.enabled) { personalizeOpen = true; return; }
        const opening = !assistantOpen;
        closeAll();
        assistantOpen = opening;
    }

    function toggleControlCenter(): void {
        if (Serp.on) { const p = Serp.panel; closeAll(); Serp.panel = p; Serp.toggle("control"); return; }
        const opening = !controlCenterOpen;
        closeAll();
        controlCenterOpen = opening;
    }

    // Abre el centro de control en la página de redes Wi-Fi.
    function openWifi(): void {
        closeAll();
        wifiPage = true;
        controlCenterOpen = true;
    }

    function toggleDashboard(): void {
        if (Serp.on) { const p = Serp.panel; closeAll(); Serp.panel = p; Serp.toggle("clock"); return; }
        const opening = !dashboardOpen;
        closeAll();
        dashboardHover = false;
        dashboardOpen = opening;
    }

    function hoverDashboard(): void {
        if (dashboardOpen || launcherOpen || controlCenterOpen || sessionOpen || wallpapersOpen)
            return;
        dashboardHover = true;
        dashboardOpen = true;
    }

    function toggleWallpapers(): void {
        const opening = !wallpapersOpen;
        closeAll();
        wallpapersOpen = opening;
    }

    function toggleCalendar(anchor: string): void {
        if (Serp.on) { toggleDashboard(); return; }
        const where = anchor === "center" ? "center" : "right";
        // abierto desde el otro reloj: se cambia de lugar en vez de cerrarse
        const opening = !calendarOpen || calendarAnchor !== where;
        closeAll();
        calendarAnchor = where;
        calendarOpen = opening;
    }

    function toggleRanitaxMenu(): void {
        const opening = !ranitaxMenuOpen;
        closeAll();
        ranitaxMenuOpen = opening;
    }

    function toggleSession(): void {
        const opening = !sessionOpen;
        closeAll();
        sessionOpen = opening;
    }

    function lock(): void {
        closeAll();
        if (live) lockPreviewRequested();
        else lockRequested();
    }

    // Personalizar y Ranitax Store son ventanas normales: abrirlas no cierra ni las cierran los paneles.
    function personalize(): void {
        closeAll();
        personalizeOpen = !personalizeOpen;
    }

    function store(): void {
        closeAll();
        storeOpen = !storeOpen;
    }

    // Abre Ranitax Store ya filtrada por un término (lanzador: «Buscar «x» en Ranitax Store»)
    function storeSearch(q: string): void {
        closeAll();
        storeQuery = "";
        storeQuery = q.trim();
        storeOpen = true;
    }

    // Abre Personalizar directo en una página (ej. «display» desde la luz nocturna)
    function personalizePage(page: string): void {
        closeAll();
        Settings.setUi("page", page);
        personalizeOpen = true;
    }

    // la luz nocturna la aplica services/NightLight (hyprsunset); se nombra aquí para que se cargue al iniciar
    readonly property bool nightLightOn: NightLight.active
    function toggleNightLight(): void {
        Settings.set("display", "nightLight", !Settings.display.nightLight);
    }

    // Modo juego: quita animaciones y desenfoque de Hyprland y activa el perfil de energía de rendimiento.
    // GameMode de Feral mientras dure el Modo Juego: gobernador de CPU en rendimiento, GPU en modo alto y sin
    // protector de pantalla, también para los juegos de Steam. «gamemoded -r» pide el modo y espera; al
    // terminar el proceso (salir del Modo Juego) el demonio lo nota y deja todo como estaba.
    Process {
        running: root.gameMode
        command: ["gamemoded", "-r"]
    }
    function setGameMode(on: bool): void {
        const was = gameMode;
        gameMode = on;
        if (on && !was) {
            _preGamePower = PowerProfiles.profile;
            if (PowerProfiles.hasPerformanceProfile)
                PowerProfiles.profile = PowerProfile.Performance;
        } else if (_preGamePower >= 0) {
            PowerProfiles.profile = _preGamePower;
            _preGamePower = -1;
        }
        Quickshell.execDetached(["ranitax-tema", "gamemode", on ? "on" : "off"]);
        if (on) gameGc.restart();
    }
    // Al entrar al Modo Juego se descargan el fondo animado, los widgets y el motor del asistente: un poco
    // después se recoge la memoria de JavaScript que dejaron, para devolverla al juego
    Timer {
        id: gameGc
        interval: 3000
        onTriggered: if (root.gameMode) gc()
    }

    // Entra al Modo consola: guarda si el Modo Juego ya estaba y lo enciende (sin animaciones ni desenfoque).
    function enterConsole(): void {
        if (!(Settings.gaming?.consoleMode ?? false)) return;
        if (!consoleSession) {
            _gameBeforeConsole = gameMode;
            consoleSession = true;
            if (!gameMode) setGameMode(true);
        }
        closeAll();
        consoleOpen = true;
    }
    // Oculta la capa sin salir (se lanzó un juego): el botón central del mando la vuelve a mostrar
    function hideConsole(): void {
        consoleOpen = false;
    }
    // Sale del todo: el escritorio queda como estaba antes de entrar (el Modo Juego solo se apaga
    // si lo encendió la consola). Las ventanas nunca se tocan: la consola es una capa encima.
    function exitConsole(): void {
        consoleOpen = false;
        if (!consoleSession) return;
        consoleSession = false;
        if (!_gameBeforeConsole) setGameMode(false);
    }
    // Botón central del mando: fuera de la consola solo entra si no hay un juego a pantalla completa
    // (ahí el botón es de Steam); dentro, muestra u oculta la capa.
    function guidePressed(): void {
        if (consoleSession) {
            if (consoleOpen) hideConsole(); else { closeAll(); consoleOpen = true; }
        } else if (!(Wm.active?.fullscreen ?? false)) {
            enterConsole();
        }
    }
    Connections {
        target: Settings.gaming
        function onConsoleModeChanged() { if (!Settings.gaming.consoleMode) root.exitConsole(); }
    }

    IpcHandler {
        target: "shell"

        function launcher(): void { root.toggleLauncher(false); }
        function clipboard(): void { root.toggleLauncher(true); }
        function controlCenter(): void { root.toggleControlCenter(); }
        function assistant(): void { root.toggleAssistant(); }
        function wifi(): void { root.openWifi(); }
        function session(): void { root.toggleSession(); }
        function dashboard(): void { root.toggleDashboard(); }
        function wallpapers(): void { root.toggleWallpapers(); }
        function ranitaxMenu(): void { root.toggleRanitaxMenu(); }
        function personalize(): void { root.personalize(); }
        function personalizePage(page: string): void { root.personalizePage(page); }
        function store(): void { root.store(); }
        function storeSearch(q: string): void { root.storeSearch(q); }
        function nightLight(): void { root.toggleNightLight(); }
        function snapLayouts(): void { root.snapRequested(); }
        function sound(name: string): void { Sounds.play(name); }
        function lock(): void { root.lock(); }
        function minimize(): void { Wm.minimizeActive(); }
        function toggleDesktop(): void { Wm.toggleDesktop(); }
        function gameMode(): void { root.setGameMode(!root.gameMode); }
        function consoleMode(): void { if (root.consoleOpen) root.exitConsole(); else root.enterConsole(); }
        function appSlot(n: int): void { Wm.activateSlot(n); }
        function brightnessUp(): void { Brightness.step(0.05); }
        function brightnessDown(): void { Brightness.step(-0.05); }
        function whatsNew(): void { if (root.whatsNew) root.whatsNew.show(); else root.whatsNewRequested = true; }
    }
}
