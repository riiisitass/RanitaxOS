#!/usr/bin/env bats
# Correcciones de las pruebas en hardware real para la v1.0 (ROG Strix G15, 1080p a 144 Hz, sesión en vivo):
# dock que no volvía a abrir apps, atajos y bordes de Hyprland, Ranitax Store sin internet y actualizador colgado,
# carátulas de YouTube Music, zonas de la barra de arriba, Personalizar (fondos, estilos, deshacer, modo macOS),
# touchpad y puntero en vivo, widgets, ciudad del clima y capturas de pantalla de a una.
# Ejecutar dentro de WSL como builder, desde la raíz del repo:  bats tests/interfaz/

setup() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    I=pkgs/ranitax-interfaz
    Q=$I/files/ranitax
    P=$Q/modules/personalize
    H=pkgs/ranitax-desktop/root/etc/skel/.config/hypr/hyprland.lua
    SHOT=pkgs/ranitax-desktop/root/usr/bin/ranitax-screenshot
    BIN=$BATS_TEST_TMPDIR/bin
    export HOME=$BATS_TEST_TMPDIR/home XDG_RUNTIME_DIR=$BATS_TEST_TMPDIR/run LOG=$BATS_TEST_TMPDIR/calls.log
    mkdir -p "$BIN" "$HOME" "$XDG_RUNTIME_DIR"
    : > "$LOG"
    export PATH=$BIN:$PATH
}

stub() { printf '#!/usr/bin/env bash\n%s\n' "$2" > "$BIN/$1"; chmod +x "$BIN/$1"; }

# ------------------------------------------------------------ P1: dock y ventanas

@test "dock: al cerrarse una ventana (closewindow de socket2) se limpia del estado al instante" {
    grep -q 'function onRawEvent' $Q/services/Wm.qml
    grep -q 'n === "closewindow"' $Q/services/Wm.qml
    grep -q 'root._clean(a)' $Q/services/Wm.qml
    grep -q 'Hyprland.refreshToplevels()' $Q/services/Wm.qml
    grep -q 'root._closed\[root._addr(h)\]' $Q/services/Wm.qml
}

@test "dock: antes de enfocar o restaurar valida con hyprctl clients -j y, si ya no existe, abre la app de nuevo" {
    grep -q 'command: \["hyprctl", "clients", "-j"\]' $Q/services/Wm.qml
    grep -q 'function activateGroup' $Q/services/Wm.qml
    grep -q 'Apps.launchFresh(g.entry)' $Q/services/Wm.qml
    grep -q 'Wm.activateGroup(g)' $Q/modules/bar/Taskbar.qml
    # la instancia nueva se lanza por Hyprland (hyprctl dispatch exec) y, si no responde «ok», como siempre
    grep -q '"hyprctl", "dispatch", `hl.dsp.exec_cmd(' $Q/services/Apps.qml
    grep -Fq "replace(/'/g, \"'\\\\''\")" $Q/services/Apps.qml
}

@test "Hyprland: entorno de D-Bus/systemd al iniciar, Ctrl+Esc abre el menú y bordes para redimensionar" {
    grep -q 'dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP' $H
    grep -Fq 'hl.bind("CTRL + Escape", shell("launcher"))' $H
    grep -Fq 'hl.bind(mod .. " + SUPER_L", shell("launcher"), { release = true })' $H
    grep -q 'resize_on_border = true,' $H
    grep -q 'extend_border_grab_area = 12,' $H
}

@test "ventanas: ninguna queda con el encabezado bajo la barra de arriba y Personalizar se puede mover" {
    grep -q 'function _keepReachable' $Q/services/Wm.qml
    grep -q 'reserved' $Q/services/Wm.qml
    grep -q 'hl.dsp.window.move({ x = ' $Q/services/Wm.qml
    grep -q 'startSystemMove' $P/Personalize.qml
    grep -q 'relative = true' $P/Personalize.qml
    # Personalizar solo flota y se centra al abrir: ninguna regla le impide moverse
    ! grep -E 'org\.quickshell.*(pin|no_move|nomove)' $H || false
}

# ------------------------------------------------------------ Ranitax Store y actualizaciones

@test "Store: sin internet lo dice claro en vez de «no está en los repositorios»" {
    grep -q 'Sin conexión a internet — Conéctate a una red para buscar o instalar aplicaciones.' $Q/modules/store/StoreWindow.qml
    grep -q 'nmcli -t networking connectivity check' $Q/modules/store/StoreWindow.qml
    grep -q 'action === "instalar" && !online' $Q/modules/store/StoreWindow.qml
}

@test "actualizador: revisa la conexión antes de pacman, tiene límite de tiempo y × / Cancelar siempre responden" {
    grep -q 'netProc.running = true' $Q/services/Updates.qml
    grep -q 'interval: 180000' $Q/services/Updates.qml
    grep -q 'function cancelUpdate' $Q/services/Updates.qml
    grep -q 'pkexec ribbit update --progreso & wait \$!' $Q/services/Updates.qml
    grep -q 'Updates.cancelUpdate()' $Q/modules/updates/UpdateDialog.qml
    grep -q 'text: Updates.canAbort ? "Cancelar"' $Q/modules/updates/UpdateDialog.qml
    # el botón × ya no se desactiva mientras actualiza
    ! grep -A4 'icon: "close"' $Q/modules/updates/UpdateDialog.qml | grep -q 'enabled: !Updates.updating' || false
}

# ------------------------------------------------------------ barra de arriba y música

@test "música: la carátula https:// (YouTube Music) se baja a una caché local; vacía = respaldo" {
    grep -q 'function resolveArt' $Q/services/Media.qml
    grep -q 'ranitax/caratulas' $Q/services/Media.qml
    grep -q 'curl -fsL --max-time 10' $Q/services/Media.qml
    grep -q 'root.artUrl = "file://" + artProc.file' $Q/services/Media.qml
    grep -q "'curl'" $I/PKGBUILD
}

@test "barra de arriba: la música y el panel de rendimiento/clima/widgets tienen zonas separadas" {
    grep -q 'readonly property bool musicOn' $Q/modules/dashboard/DashboardZone.qml
    grep -q 'margins.left: musicOn' $Q/modules/dashboard/DashboardZone.qml
    grep -q 'yieldToDashboard' $Q/modules/island/Island.qml
    grep -q 'hovered && !Shell.dashboardOpen ? "musicBig"' $Q/modules/island/Island.qml
    grep -q 'text: "space_dashboard"' $Q/modules/island/Island.qml
}

# ------------------------------------------------------------ Personalizar

@test "Personalizar: al aplicar fondo o estilo se oculta la ventana entera (~1,2 s), sin superficie negra" {
    grep -q 'function onWallpaperPeekChanged' $P/Personalize.qml
    grep -q 'Wm.minimize(w)' $P/Personalize.qml
    ! grep -q 'color: Shell.wallpaperPeek ? "transparent"' $P/Personalize.qml || false
    grep -q 'interval: 1200; onTriggered: root.wallpaperPeek = false' $Q/services/Shell.qml
    grep -q 'Shell.peekWallpaper()' $P/StylesPage.qml
}

@test "Estilos: las miniaturas de RanitaxOS usan su propio fondo (no el actual)" {
    grep -q 'Settings.styleWalls\[st.id\]' $P/StylesPage.qml
}

@test "Fondos: pestañas Sistema y Mis fondos" {
    grep -q 'property string wallTab: "sistema"' $P/ColorsPage.qml
    grep -q '{ v: "sistema", t: "Sistema"' $P/ColorsPage.qml
    grep -q 't: "Mis fondos"' $P/ColorsPage.qml
    grep -q 'readonly property var myWalls' $P/ColorsPage.qml
}

@test "Deshacer revierte el último cambio (con tooltip) y al cerrar Personalizar se guarda lo pendiente" {
    grep -q 'tooltip: "Deshacer último cambio"' $P/Personalize.qml
    grep -q 'property var _history' $Q/services/Settings.qml
    grep -q 'const e = h.pop();' $Q/services/Settings.qml
    grep -q 'function flush' $Q/services/Settings.qml
    grep -q 'Settings.flush()' $P/Personalize.qml
    grep -q 'property string tooltip' $Q/components/PillButton.qml
}

@test "modo macOS: la esquina de arriba a la izquierda es solo el menú Ranitax (sin cajón de apps)" {
    grep -q 'readonly property bool macLayout' $Q/services/Shell.qml
    grep -q 'visible: !Shell.macLayout' $Q/modules/bar/RanitaxMenu.qml
    grep -q 's === "corner" && Shell.macLayout ? "center" : s' $Q/modules/launcher/Launcher.qml
}

# ------------------------------------------------------------ touchpad y puntero en vivo

@test "ranitax-tema: tamaño del puntero en el Lua de Hyprland (XCURSOR_SIZE) y aplicación en vivo" {
    T=$I/tema
    export RANITAX_DEV=1 RANITAX_SHARE="$T" RANITAX_SYSTEM_SETTINGS="$T/settings.json"
    export XDG_CONFIG_HOME="$HOME/.config" XDG_STATE_HOME="$HOME/.local/state" XDG_DATA_HOME="$HOME/.local/share"
    stub systemd-detect-virt 'exit 1'
    run python3 $T/ranitax-tema set mouse.cursorSize 48
    [ "$status" -eq 0 ]
    grep -q 'hl.env("XCURSOR_SIZE", "48")' "$XDG_STATE_HOME/ranitax/hyprland-tema.lua"
    run python3 $T/ranitax-tema set mouse.cursorSize 999
    grep -q 'hl.env("XCURSOR_SIZE", "24")' "$XDG_STATE_HOME/ranitax/hyprland-tema.lua"
    grep -q '"hyprctl", "setcursor", CURSOR_THEME, size' $T/ranitax-tema
    grep -q '"hyprctl", "keyword", "input:touchpad:natural_scroll", natural' $T/ranitax-tema
}

# ------------------------------------------------------------ widgets y clima

@test "widgets: «×» para quitarlos, la posición se guarda al soltar y hay Batería y Bluetooth" {
    grep -q 'signal removeRequested' $Q/modules/desktop/DesktopWidget.qml
    grep -q 'onRemoveRequested: id => win.removeWidget(id)' $Q/modules/desktop/DesktopIcons.qml
    grep -q 'function savePosition' $Q/modules/desktop/DesktopWidget.qml
    grep -q 'type: "battery"' $Q/modules/desktop/DesktopIcons.qml
    grep -q 'type: "battery"' $P/DesktopPage.qml
    grep -q 'd.batteryAvailable' $Q/modules/desktop/DesktopWidget.qml
}

@test "clima: buscador con lista (ciudad, región, país) que guarda las coordenadas exactas" {
    grep -q 'geocoding-api.open-meteo.com/v1/search' $Q/services/Weather.qml
    grep -q 'function chooseCity' $Q/services/Weather.qml
    grep -q 'cityLat: r.lat, cityLon: r.lon' $Q/services/Weather.qml
    grep -q 'property real cityLat: 0' $Q/services/Settings.qml
    grep -q '"cityLat": 0' $I/tema/settings.json
    grep -q 'model: Weather.cityResults' $P/LockPage.qml
}

# ------------------------------------------------------------ capturas de pantalla

@test "ranitax-screenshot: solo una captura a la vez (Impr Pant repetido no apila capas de slurp)" {
    grep -q 'flock -n 9 || exit 0' $SHOT
    stub xdg-user-dir "echo $BATS_TEST_TMPDIR/img"
    stub slurp 'echo slurp >> "$LOG"; sleep 2; echo "0,0 10x10"'
    stub grim 'echo grim >> "$LOG"; printf png'
    stub wl-copy 'cat > /dev/null; echo wl-copy >> "$LOG"'
    stub notify-send 'echo notify >> "$LOG"'
    stub pgrep 'exit 1'
    bash $SHOT zona &
    local primera=$!
    sleep 0.5
    run bash $SHOT zona          # la segunda sale sin abrir otra selección
    [ "$status" -eq 0 ]
    wait "$primera"
    [ "$(grep -c '^slurp$' "$LOG")" -eq 1 ]
    grep -q '^wl-copy$' "$LOG"
    # terminada la primera, se puede volver a capturar
    run bash $SHOT zona
    [ "$(grep -c '^slurp$' "$LOG")" -eq 2 ]
}

@test "ranitax-screenshot: Esc en la selección libera el bloqueo" {
    stub xdg-user-dir "echo $BATS_TEST_TMPDIR/img"
    stub slurp 'echo slurp >> "$LOG"; exit 1'
    stub pgrep 'exit 1'
    run bash $SHOT zona
    [ "$status" -eq 0 ]
    run bash $SHOT zona
    [ "$(grep -c '^slurp$' "$LOG")" -eq 2 ]
}

# ------------------------------------------------------------ Capturas de la web (VM, 2026-12-06)

@test "barra y dock: las ventanas propias del shell se distinguen por su título (la tienda no sale como Personalizar)" {
    grep -q '"Ranitax Store": "ranitax-store"' $Q/services/Wm.qml
    grep -q '"Personalizar": "ranitax-personalize"' $Q/services/Wm.qml
    grep -q 'const id = root.winId(w);' $Q/services/Wm.qml
    grep -q 'name: Wm.winIcon(activeApp.win)' $Q/modules/bar/Bar.qml
    grep -q 'text: Wm.winName(activeApp.win)' $Q/modules/bar/Bar.qml
    grep -q 'Wm.winIcon(winRow.modelData)' $Q/modules/bar/Dock.qml
    grep -q 'title: "Ranitax Store"' $Q/modules/store/StoreWindow.qml
}

@test "Personalizar → Ventanas: las tarjetas de estilos rápidos tienen la misma altura" {
    grep -A6 'id: decPreset' $P/WindowsPage.qml | grep -q 'Layout.fillHeight: true'
}

@test "bienvenida: la animación de entrada termina con todas las tarjetas y el pie enteros (stage(5) = 1)" {
    f=$Q/modules/welcome/Welcome.qml
    grep -q 'progress - 0.10 - i \* 0.08) / 0.42' "$f"
    python3 -c 'print(min(1, max(0, (1.0 - 0.10 - 5 * 0.08) / 0.42)))' | grep -qx '1'
}

@test "batería: enchufado se decide con UPower.onBattery (al instante), no con el estado Charging" {
    for f in components/LiveWallpaper.qml modules/Background.qml modules/bar/Status.qml modules/desktop/DesktopWidget.qml modules/serpantium/SerpBar.qml modules/serpantium/SerpPanels.qml; do
        grep -q "UPower.onBattery" "$Q/$f"
        if grep -q "UPowerDeviceState.Charging" "$Q/$f"; then echo "$f"; return 1; fi
    done
}
