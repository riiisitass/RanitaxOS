#!/usr/bin/env bats
# Correcciones de las pruebas en hardware real (ASUS ROG Strix G15, 1920x1080 a 144 Hz, sesión en vivo).
# Ejecutar dentro de WSL como builder, desde la raíz del repo:  bats tests/desktop/

setup() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    R=pkgs/ranitax-desktop/root
    I=pkgs/ranitax-interfaz
    Q=$I/files/ranitax
    H=$R/etc/skel/.config/hypr/hyprland.lua
    BIN=$BATS_TEST_TMPDIR/bin
    mkdir -p "$BIN"
}

stub() { printf '#!/bin/sh\n%s\n' "$2" > "$BIN/$1"; chmod +x "$BIN/$1"; }

@test "Hyprland: el mouse no salta al restaurar, XWayland escalado y animación suave al minimizar/restaurar" {
    grep -qF 'cursor = { no_warps = true },' "$H"
    [ -z "$(grep -F force_zero_scaling "$H")" ]
    grep -qF 'hl.animation({ leaf = "specialWorkspace"' "$H"
    grep -qF 'hl.animation({ leaf = "windowsMove"' "$H"
    grep -qF 'hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })' "$H"
}

@test "Hyprland: kitty abre en 900x560 y Personalizar, Ranitax Store y Calamares quedan centrados en el área útil" {
    grep -qF 'size = "900 560"' "$H"
    grep -qF 'name = "ventanas-ranitax", match = { class = "^(org.quickshell)$", title = "^(Personalizar|Ranitax Store)$" }' "$H"
    grep -qF 'name = "instalador", match = { class = "^(calamares|io.calamares.calamares)$" }' "$H"
    grep -q 'Math.round(availW \* 0.72)' "$Q/modules/store/StoreWindow.qml"
}

@test "sesión en vivo: sin hypridle y «Bloquear» abre solo la vista previa (liveuser no tiene contraseña)" {
    grep -qF '[ -d /run/archiso ] || [ \"$USER\" = liveuser ] || exec hypridle' "$H"
    grep -q 'readonly property bool live: Quickshell.env("USER") === "liveuser" || liveCheck.found' "$Q/services/Shell.qml"
    grep -q 'if (live) lockPreviewRequested();' "$Q/services/Shell.qml"
    grep -q 'function onLockPreviewRequested()' "$Q/modules/lock/Lock.qml"
    grep -q 'function lockAsleep(): void { if (Shell.live) return;' "$Q/modules/lock/Lock.qml"
}

@test "pantalla de bloqueo: sin la rana que gira junto a la hora y sin «Bloquear ahora» en Personalizar" {
    ! grep -q 'Spin {' "$Q/modules/lock/LockSurface.qml"
    ! grep -q 'Bloquear ahora' "$Q/modules/personalize/LockPage.qml"
    grep -q 'text: "Ver pantalla de bloqueo"; icon: "visibility"; strong: true' "$Q/modules/personalize/LockPage.qml"
    grep -q 'text: "Aplicar"; icon: "check"; strong: true' "$Q/modules/personalize/LockPage.qml"
}

@test "tapa del portátil: suspende de verdad (instalado y en vivo)" {
    t=pkgs/ranitax-settings/root/etc/systemd/logind.conf.d/10-ranitax-tapa.conf
    grep -qx 'HandleLidSwitch=suspend' "$t"
    grep -qx 'HandleLidSwitchExternalPower=suspend' "$t"
    grep -q 'etc/systemd/logind.conf.d/10-ranitax-tapa.conf' pkgs/ranitax-settings/PKGBUILD
    l=profile/airootfs/etc/systemd/logind.conf.d/do-not-suspend.conf
    ! grep -q 'HandleLidSwitch=ignore' "$l"
    grep -qx 'HandleLidSwitch=suspend' "$l"
}

@test "dock: ocultado inteligente con ventanas maximizadas y botón Cerrar en la vista previa" {
    d=$Q/modules/bar/Dock.qml
    grep -q 'readonly property bool intelli: (Settings.dock.intellihide ?? true) && !Settings.windows.tiling' "$d"
    grep -q 'exclusiveZone: allowed && shown && !autohide && !intelli ? barH + gap : 0' "$d"
    [ "$(grep -c 'tooltip: "Cerrar ventana"' "$d")" -eq 2 ]
    grep -q 'property bool intellihide: true' "$Q/services/Settings.qml"
    grep -q '"intellihide": true' "$I/tema/settings.json"
    grep -q 'Settings.set("dock", "intellihide", c)' "$Q/modules/personalize/TaskbarPage.qml"
    grep -q 'exclusiveZone: visible && !covered ? (floating ? Math.round(implicitHeight / 2 + 3 + Theme.barPillHeight / 2) : implicitHeight) : 0' "$Q/modules/bar/Bar.qml"
}

@test "música: la píldora usa el reproductor estable con espera de 400 ms (sin alternar al cambiar de pista)" {
    m=$Q/services/Media.qml
    [ "$(grep -c 'interval: 400' "$m")" -eq 2 ]
    grep -q 'if (player && list.indexOf(player) >= 0 && player.isPlaying) return player;' "$m"
    grep -q 'if (rawTitle === "") return;' "$m"
    grep -q 'readonly property var playing: Media.player' "$Q/modules/island/Island.qml"
    ! grep -q 'Mpris.players.values.find(p => p.isPlaying)' "$Q/modules/island/Island.qml"
}

@test "Wi-Fi: botón de ojo para ver la contraseña antes de conectar" {
    w=$Q/modules/controlcenter/WifiView.qml
    grep -q 'echoMode: reveal ? TextInput.Normal : TextInput.Password' "$w"
    grep -q 'icon: pwInput.reveal ? "visibility_off" : "visibility"' "$w"
}

@test "teclado latam por defecto y elegible (latam/es) en Personalizar e indicado en el instalador" {
    grep -q 'kb_layout = "latam",' "$H"
    grep -q '{ v: "latam", t: "Latinoamericano"' "$Q/modules/personalize/InputPage.qml"
    grep -q '{ v: "es", t: "España"' "$Q/modules/personalize/InputPage.qml"
    grep -q 'Español (Latinoamericano)' pkgs/ranitax-installer/root/etc/calamares/branding/ranitax/antes-de-empezar.qml
}

@test "kitty: pegar con clic derecho, copiar al seleccionar y Ctrl+C copia si hay selección" {
    k=$R/etc/skel/.config/kitty/kitty.conf
    grep -qx 'copy_on_select clipboard' "$k"
    grep -qx 'mouse_map right press ungrabbed paste_from_clipboard' "$k"
    grep -qx 'map ctrl+c copy_or_interrupt' "$k"
    grep -q 'Ctrl+Shift+V' "$R/usr/bin/ranitax-keys"
}

@test "ventilador: solo en ASUS, con ícono propio en la notificación" {
    v=$R/usr/lib/ranitax/ranitax-ventilador
    stub asusctl 'echo "asusctl $*" >> "$BATS_TEST_TMPDIR/calls"; [ "$1 $2" = "profile get" ] && echo "Active profile: Quiet"; true'
    stub notify-send 'echo "notify-send $*" >> "$BATS_TEST_TMPDIR/calls"'
    mkdir -p "$BATS_TEST_TMPDIR/root/sys/class/dmi/id"
    echo "Micro-Star International" > "$BATS_TEST_TMPDIR/root/sys/class/dmi/id/sys_vendor"
    PATH=$BIN:$PATH RANITAX_ROOT=$BATS_TEST_TMPDIR/root run sh "$v"
    [ "$status" -eq 0 ]
    [ ! -f "$BATS_TEST_TMPDIR/calls" ]
    echo "ASUSTeK COMPUTER INC." > "$BATS_TEST_TMPDIR/root/sys/class/dmi/id/sys_vendor"
    PATH=$BIN:$PATH RANITAX_ROOT=$BATS_TEST_TMPDIR/root run sh "$v"
    [ "$status" -eq 0 ]
    grep -q 'asusctl profile next' "$BATS_TEST_TMPDIR/calls"
    grep -q 'x-ranitax-icon:mode_fan' "$BATS_TEST_TMPDIR/calls"
    grep -q 'Ventilador: Silencio' "$BATS_TEST_TMPDIR/calls"
    grep -q 'Notifs.symbolFor(win.notif)' "$Q/modules/island/Island.qml"
    grep -q 'text: Notifs.symbolFor(root.notif)' "$Q/modules/notifications/NotifCard.qml"
    grep -q 'visible: hwCard.asus' "$Q/modules/controlcenter/ControlCenter.qml"
}

@test "lanzador: sin resultados ofrece «Buscar en Ranitax Store» y la tienda abre filtrada" {
    grep -q 'text: "Buscar «" + search.text.trim() + "» en Ranitax Store"' "$Q/modules/launcher/Launcher.qml"
    grep -q 'Shell.storeSearch(search.text)' "$Q/modules/launcher/Launcher.qml"
    grep -q 'function storeSearch(q: string): void' "$Q/services/Shell.qml"
    grep -q 'function onStoreQueryChanged() { win.takeShellQuery(); }' "$Q/modules/store/StoreWindow.qml"
}

@test "Ranitax Store: «Instalado correctamente», botón Abrir, sin duplicar Destacados y lanzador al día" {
    s=$Q/modules/store/StoreWindow.qml
    grep -q '"Instalado correctamente"' "$s"
    grep -q 'text: "Abrir"' "$s"
    grep -q 'onClicked: win.launchApp(win.selectedApp)' "$s"
    grep -q 'const shown = featuredApps.slice(0, 3)' "$s"
    grep -q 'win.refreshLauncher();' "$s"
    grep -q 'maximumLineCount: 400' "$s"
    grep -q 'flatpak/exports/share:/var/lib/flatpak/exports/share' "$R/usr/bin/ranitax-hypr-launch"
}

@test "ranitax-hypr-launch agrega las carpetas de Flatpak a XDG_DATA_DIRS una sola vez" {
    stub start-hyprland 'echo "$XDG_DATA_DIRS"'
    stub systemd-detect-virt 'echo none'
    PATH=$BIN:$PATH HOME=/home/u XDG_DATA_HOME= XDG_DATA_DIRS=/usr/share run "$R/usr/bin/ranitax-hypr-launch"
    [ "$output" = "/home/u/.local/share/flatpak/exports/share:/var/lib/flatpak/exports/share:/usr/share" ]
    PATH=$BIN:$PATH XDG_DATA_DIRS=/var/lib/flatpak/exports/share:/usr/share run "$R/usr/bin/ranitax-hypr-launch"
    [ "$output" = "/var/lib/flatpak/exports/share:/usr/share" ]
}

@test "Steam: ícono correcto en el dock (steamwebhelper) y aviso «Iniciando Steam…»" {
    grep -q '"steamwebhelper": "steam"' "$Q/services/Wm.qml"
    grep -q 'Iniciando Steam…' "$Q/services/Apps.qml"
}

@test "sin estela del cursor (lag severo)" {
    [ ! -f "$Q/modules/CursorTrail.qml" ]
    ! grep -rq 'CursorTrail\|cursorTrail' "$Q"
}

@test "luz nocturna: la interfaz mantiene hyprsunset con la calidez elegida" {
    n=$Q/services/NightLight.qml
    grep -q 'command: \["hyprsunset", "-t", String(root.temperature)\]' "$n"
    grep -q 'running: root.ready && root.active && !root.restarting' "$n"
    grep -q 'readonly property bool nightLightOn: NightLight.active' "$Q/services/Shell.qml"
    grep -q 'hyprsunset' pkgs/ranitax-desktop/PKGBUILD
}

@test "Rendimiento: tarjetas fijas (sin volver a 0) y °C en el anillo de temperatura" {
    d=$Q/modules/dashboard/Dashboard.qml
    grep -q 'model: 4' "$d"
    grep -q 'index === 3 ? (SysInfo.temp > 0 ? Math.round(SysInfo.temp) + " °C"' "$d"
    grep -q 'text: gauge.centerTxt' "$d"
}

@test "Personalizar: menú lateral en 3 grupos, sin fondos Nebulosa/Montañas/Biblioteca/Aurora/Serpantium y se aparta al aplicar" {
    p=$Q/modules/personalize/Personalize.qml
    grep -q '{ t: "Apariencia", ids:' "$p"
    grep -q '{ t: "Escritorio", ids:' "$p"
    grep -q '{ t: "Sistema", ids:' "$p"
    # v1.0: en vez de transparentarse (dejaba la superficie en negro) la ventana entera se oculta un momento
    grep -q 'if (Shell.wallpaperPeek) Wm.minimize(w);' "$p"
    grep -q 'Shell.peekWallpaper();' "$Q/modules/personalize/ColorsPage.qml"
    for f in nebulosa montanas biblioteca aurora; do
        [ ! -e "$I/fondos/animados/$f.mp4" ] || { echo "sigue $f"; return 1; }
    done
    [ ! -e "$I/fondos/serpantium.jpg" ]
    ! grep -q 'fondos/animados' "$I/PKGBUILD"
    ! grep -rqE 'nebulosa|aurora\.mp4|animados/thumbs/aurora' "$Q/modules/welcome/Welcome.qml"
}
