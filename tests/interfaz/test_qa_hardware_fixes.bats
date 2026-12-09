#!/usr/bin/env bats
# Correcciones de QA en hardware real (BUG-01 a BUG-08), RAM/CPU/gaming y actualizaciones seguras.
# Ejecutar dentro de WSL como builder, desde la raíz del repo:  bats tests/interfaz/

setup() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    Q=pkgs/ranitax-interfaz/files/ranitax
    T=pkgs/ranitax-interfaz/tema/ranitax-tema
    S=pkgs/ranitax-settings/root
    D=pkgs/ranitax-desktop/root
    R=pkgs/ribbit
}

@test "live iso: cow_spacesize=75% en entradas UEFI y Syslinux y tope de journal en RAM" {
    grep -q 'cow_spacesize=75%' profile/efiboot/loader/entries/01-ranitax.conf
    grep -q 'cow_spacesize=75%' profile/efiboot/loader/entries/02-ranitax-compatible.conf
    [ "$(grep -c 'cow_spacesize=75%' profile/syslinux/archiso_sys-linux.cfg)" -eq 2 ]
    grep -qx 'RuntimeMaxUse=64M' profile/airootfs/etc/systemd/journald.conf.d/volatile-storage.conf
}

@test "wifi: powersave=2 en NetworkManager y Net/WifiView limpian estado fantasma y timeout" {
    grep -qx 'wifi.powersave = 2' "$S/etc/NetworkManager/conf.d/ranitax-wifi.conf"
    grep -q 'etc/NetworkManager/conf.d/ranitax-wifi.conf' pkgs/ranitax-settings/PKGBUILD
    grep -q 'id: scanTimeout' "$Q/services/Net.qml"
    grep -q 'onWifiEnabledChanged' "$Q/services/Net.qml"
    grep -q 'onWifiChanged' "$Q/services/Net.qml"
    grep -q 'visible: Net.status !== "" && !pwBox.busy && (Net.statusError || Net.demo || (Net.hasDevice && Net.wifiEnabled))' "$Q/modules/controlcenter/WifiView.qml"
    grep -q 'text: "Reintentar"' "$Q/modules/controlcenter/WifiView.qml"
}

@test "batería: el color de la insignia sigue a la carga (verde ≥50 %), no a si está enchufado" {
    local s=$Q/modules/bar/Status.qml
    grep -q 'batAccent: batPct < 0.2 ? Theme.error : (batPct < 0.5 ? Theme.tertiary : Theme.primary)' "$s"
    ! grep -q 'batAccent: batPlugged' "$s" || false
}

@test "wifi: la tarjeta sin adaptador / apagado crece con su contenido y no tapa la configuración avanzada" {
    local w=$Q/modules/controlcenter/WifiView.qml
    grep -q 'implicitHeight: stateCol.implicitHeight + 32' "$w"
    ! grep -q 'implicitHeight: 96' "$w" || false
    grep -q 'text: "Encender Wi-Fi"' "$w"
    # sin adaptador no se muestran el interruptor ni el botón de buscar
    grep -q 'visible: Net.hasDevice$' "$w"
    grep -q 'visible: Net.hasDevice && Net.wifiEnabled$' "$w"
}

@test "ventanas: Thunar, Sober y Flatpaks sin CSD reciben barra de título en Wm y ranitax-tema" {
    grep -q 'def ensure_hyprbars_loaded' "$T"
    for pat in 'org\.xfce\..*' 'org\.vinegarhq\.Sober' 'space\.bigrat\.mocktail'; do
        grep -qF "$pat" "$T"
        grep -qF "$pat" "$BATS_TEST_DIRNAME/../../pkgs/ranitax-interfaz/bin/ranitax-wm"
    done
}

@test "audio: PipeWire/WirePlumber tienen Restart=on-failure, D-Bus inicia antes y recuperación en ControlCenter" {
    local u
    for u in pipewire.service.d pipewire-pulse.service.d wireplumber.service.d; do
        grep -qx 'Restart=on-failure' "$S/usr/lib/systemd/user/$u/10-ranitax-restart.conf"
        grep -qx 'RestartSec=1' "$S/usr/lib/systemd/user/$u/10-ranitax-restart.conf"
    done
    grep -q 'dbus-update-activation-environment --systemd .*XDG_DATA_DIRS.*systemctl --user start pipewire\.socket pipewire-pulse\.socket wireplumber\.service' "$D/etc/skel/.config/hypr/hyprland.lua"
    grep -q 'Sin salida de audio' "$Q/modules/controlcenter/ControlCenter.qml"
    grep -q 'systemctl.*--user.*restart.*pipewire' "$Q/modules/controlcenter/ControlCenter.qml"
}

@test "sober y tienda: override X11 en híbrida/NVIDIA y sanitización de logs/fuente" {
    grep -q '_tienda_post_install_flatpak' "$R/lib/tienda.sh"
    grep -q 'flatpak override --user --nosocket=wayland --socket=x11 org.vinegarhq.Sober' "$R/lib/tienda.sh"
    grep -q 'flatpak override --user --nosocket=wayland --socket=x11 org.vinegarhq.Sober' "$D/usr/bin/ranitax-shell"
    grep -q 'function sanitizeLog' "$Q/modules/store/StoreWindow.qml"
    grep -q 'font.family: "JetBrainsMono Nerd Font"' "$Q/modules/store/StoreWindow.qml"
}

@test "iconos Flatpak: Apps.iconPathFor resuelve hicolor/exports y se usa en AppIcon, Serpantium y notificaciones" {
    grep -q 'function iconPathFor' "$Q/services/Apps.qml"
    grep -q '/var/lib/flatpak/exports/share/icons/hicolor' "$Q/services/Apps.qml"
    grep -q 'Apps.iconPathFor(root.iconName)' "$Q/components/AppIcon.qml"
    grep -q 'Apps.iconPathFor(app.modelData.icon)' "$Q/modules/serpantium/SerpBar.qml"
    grep -q 'Apps.iconPathFor(row.modelData.icon)' "$Q/modules/serpantium/SerpLauncher.qml"
    grep -q 'Apps.iconPathFor(notif.appIcon)' "$Q/modules/notifications/NotifCard.qml"
    grep -q 'Apps.iconPathFor(win.notif.appIcon)' "$Q/modules/island/Island.qml"
}

@test "reloj escritorio: usa SystemClock en tiempo real y evita duplicarse en escritorio vacío" {
    grep -q 'SystemClock {' "$Q/modules/desktop/DesktopWidget.qml"
    ! grep -q 'interval: 15000' "$Q/modules/desktop/DesktopWidget.qml"
    grep -q 'function hasVisibleOn' "$Q/services/Wm.qml"
    grep -q 'function desktopClockVisibleOn' "$Q/services/Shell.qml"
    grep -q 'yieldToDesktopClock' "$Q/modules/island/Island.qml"
    grep -q 'Shell.desktopClockVisibleOn' "$Q/modules/bar/Bar.qml"
}

@test "xwayland y electron: Wayland nativo en skel, launch y tema, sin force_zero_scaling" {
    grep -q 'ELECTRON_OZONE_PLATFORM_HINT' "$D/etc/skel/.config/hypr/hyprland.lua"
    grep -q 'ELECTRON_OZONE_PLATFORM_HINT' "$D/usr/bin/ranitax-hypr-launch"
    grep -q 'ELECTRON_OZONE_PLATFORM_HINT' "$T"
    [ -z "$(grep -F force_zero_scaling "$T")" ]
}

@test "actualizaciones seguras: solo ranitaxCount > 0 abre dialogOpen y valida exit code real de checkupdates" {
    grep -q '!CU=' "$Q/services/Updates.qml"
    grep -q 'cuCode === 0 || cuCode === 2' "$Q/services/Updates.qml"
    grep -q 'if (root.ranitaxCount > 0)' "$Q/services/Updates.qml"
    grep -q 'if (cuOk) Settings.setUi("firstBootUpdatePrompted", true);' "$Q/services/Updates.qml"
    grep -q 'function sanitizeLog' "$Q/services/Updates.qml"
    grep -q 'interval: 60000; running: !Shell.gameMode' "$Q/services/Updates.qml"
}

@test "RAM, CPU y gaming: Launcher bajo LazyPanel y timers/animaciones pausados en Modo Juego, fullscreen y bloqueo" {
    grep -q 'LazyPanel { open: Shell.launcherOpen && (!Serp.on || Shell.clipboardMode); Component { Launcher {} } }' "$Q/shell.qml"
    grep -q 'function syncOpen()' "$Q/modules/launcher/Launcher.qml"
    grep -q '!Shell.locked && (root.active || (root.users > 0 && !Shell.gameMode' "$Q/services/SysInfo.qml"
    grep -q 'running: !Shell.gameMode && !(root.active?.fullscreen ?? false) && !Shell.locked' "$Q/services/Wm.qml"
    grep -q 'running: root.visible && !Shell.gameMode && !(Wm.active?.fullscreen ?? false) && !Shell.locked' "$Q/components/Glass.qml"
    grep -q 'follow: on && !weak && !Shell.gameMode && !(Wm.active?.fullscreen ?? false) && !Shell.locked' "$Q/services/Atomic.qml"
    grep -q '!Shell.gameMode && !Shell.locked' "$Q/modules/island/Island.qml"
    grep -q '!Shell.gameMode && !(Wm.active?.fullscreen ?? false) && !Shell.locked' "$Q/modules/serpantium/SerpBar.qml"
    grep -q 'running: w.type === "weather" && !Shell.locked && !Shell.gameMode' "$Q/modules/desktop/DesktopWidget.qml"
}

@test "pulido: Bluetooth sin fantasmas, Media cacheada y fuente JetBrainsMono Nerd Font en toda la interfaz" {
    grep -q 'enabled ? Bluetooth.devices.values.filter' "$Q/services/Bt.qml"
    grep -q 'musicCard.mediaArt' "$Q/modules/controlcenter/ControlCenter.qml"
    ! grep -rq '"JetBrains Mono"' "$Q/"
    ! grep -rq 'Qt\.locale("es_ES")' "$Q/"
    grep -q 'Theme.brandCyan' "$Q/modules/island/Island.qml"
}

@test "ventanas foco: fadeSwitch desactivado y pantalla completa siempre opaca en tema y skel" {
    grep -qF 'hl.animation({ leaf = "fadeSwitch", enabled = false })' "$T"
    grep -qF 'hl.window_rule({ name = "tema-pantalla-completa-opaca", match = { fullscreen = true }, opaque = true })' "$T"
    grep -qF 'hl.animation({ leaf = "fadeSwitch", enabled = false })' "$D/etc/skel/.config/hypr/hyprland.lua"
}

@test "ranitax-grub-install: UEFI normal, fallback --no-nvram protegiendo Windows BOOTX64.EFI y disco limpio" {
    local bin=$BATS_TEST_TMPDIR/bin efi=$BATS_TEST_TMPDIR/efi log=$BATS_TEST_TMPDIR/calls
    mkdir -p "$bin" "$efi/EFI/BOOT"
    cat > "$bin/grub-install" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$log"
if [[ \${FAIL_NVRAM:-0} == 1 && " \$* " != *" --no-nvram "* ]]; then
    exit 1
fi
exit 0
EOF
    chmod +x "$bin/grub-install"
    export PATH=$bin:$PATH

    # Caso 1: UEFI normal
    run "$R/ranitax-grub-install" --target=x86_64-efi --efi-directory="$efi" --bootloader-id=RanitaxOS
    [ "$status" -eq 0 ]
    grep -q -- '--disable-shim-lock --modules=' "$log"
    ! grep -q -- '--no-nvram' "$log" || false

    # Caso 2: falla NVRAM con BOOTX64.EFI de Windows presente -> --no-nvram sin --removable
    : > "$log"
    touch "$efi/EFI/BOOT/BOOTX64.EFI"
    FAIL_NVRAM=1 run "$R/ranitax-grub-install" --target=x86_64-efi --efi-directory="$efi" --bootloader-id=RanitaxOS
    [ "$status" -eq 0 ]
    grep -q -- '--no-nvram' "$log"
    ! grep -q -- '--removable' "$log" || false
    [ ! -e "$efi/EFI/BOOT/ranitax-respaldo" ]

    # Caso 3: falla NVRAM en disco limpio -> --no-nvram y además --removable
    : > "$log"
    rm -f "$efi/EFI/BOOT/BOOTX64.EFI"
    FAIL_NVRAM=1 run "$R/ranitax-grub-install" --target=x86_64-efi --efi-directory="$efi" --bootloader-id=RanitaxOS
    [ "$status" -eq 0 ]
    grep -q -- '--no-nvram --removable' "$log"
    [ -f "$efi/EFI/BOOT/ranitax-respaldo" ]

    # Caso 4: reinstalación con NVRAM sana y respaldo propio -> también se actualiza el respaldo
    : > "$log"
    touch "$efi/EFI/BOOT/BOOTX64.EFI"
    run "$R/ranitax-grub-install" --target=x86_64-efi --efi-directory="$efi" --bootloader-id=RanitaxOS
    [ "$status" -eq 0 ]
    grep -q -- '--no-nvram --removable' "$log"

    ! grep -qE 'siempre|si-es-nuestro' "$log" || false

    # Caso 5: NVRAM sana sin respaldo -> no se crea ninguno
    : > "$log"
    rm -rf "$efi/EFI/BOOT"
    run "$R/ranitax-grub-install" --target=x86_64-efi --efi-directory="$efi" --bootloader-id=RanitaxOS
    [ "$status" -eq 0 ]
    ! grep -q -- '--removable' "$log" || false
}

@test "reloj escritorio: pregunta al agregar widget y mantiene acceso al panel desde la barra" {
    grep -q 'property bool hideTopClockWithWidget: false' "$Q/services/Settings.qml"
    grep -q 'if (!Settings.appearance.hideTopClockWithWidget) return false;' "$Q/services/Shell.qml"
    grep -q 'property bool clockPillPrompt: false' "$Q/modules/desktop/DesktopIcons.qml"
    grep -q '"Ocultar reloj superior"' "$Q/modules/desktop/DesktopIcons.qml"
    grep -q 'text: "widgets"' "$Q/modules/island/Island.qml"
    grep -q 'text: "Abrir el panel"' "$Q/modules/island/Island.qml"
    ! grep -qE '^\s*visible:.*!yieldToDesktopClock' "$Q/modules/island/Island.qml"
}

@test "bienvenida cristal: usa GlassSheen estilo Apple sin losas blancas en Atomic" {
    grep -q 'component GlassSheen: Item' "$Q/modules/welcome/Welcome.qml"
    grep -q 'Atomic.blurUrl' "$Q/modules/welcome/Welcome.qml"
    [ "$(grep -E 'Theme\.(surfaceContainer|surfaceHigh|surfaceHighest)' "$Q/modules/welcome/Welcome.qml" | grep -cvE 'Atomic\.on')" -eq 0 ]
    grep -q 'color: Atomic.on ? "transparent" : Theme.alpha(Theme.surfaceHigh, 0.97)' "$Q/modules/bar/Dock.qml"
    grep -q 'color: Atomic.on ? "transparent" : Theme.alpha(Theme.surfaceHigh, 0.98)' "$Q/modules/bar/Dock.qml"
}


@test "dock con la ranita del menú, sin «Instalar el sistema» duplicado ni herramientas técnicas en el menú" {
    grep -q 'readonly property string startMark: mark' "$Q/services/Theme.qml"
    grep -q 'a.id !== "calamares"' "$Q/services/Apps.qml"
    for id in xfce4-about lstopo qv4l2 blueman-adapters thunar-settings; do grep -q "\"$id\"" "$Q/services/Apps.qml"; done
}

@test "ventanas: la Store trae botones propios y Heroic recibe barra de hyprbars" {
    grep -q 'WindowControls {' "$Q/modules/store/StoreWindow.qml"
    grep -q 'onClose: Shell.storeOpen = false' "$Q/modules/store/StoreWindow.qml"
    ! grep -q 'Hh\]eroic' pkgs/ranitax-interfaz/tema/ranitax-tema || false
    ! grep -q 'Hh\]eroic' "$Q/services/Wm.qml" || false
}

@test "reloj del escritorio: estilo bloqueo por defecto, fino, tamaño y fecha desde su menú" {
    local w=$Q/modules/desktop/DesktopWidget.qml
    grep -q 'data_.style ?? "bloqueo"' "$w"
    grep -q 'RollDigit {' "$w"
    grep -q 'function clockOptions' "$Q/modules/desktop/DesktopIcons.qml"
    [ -f "$Q/components/RollDigit.qml" ]
}

@test "widgets nuevos: calendario, música y apps favoritas; aparecen con animación" {
    local w=$Q/modules/desktop/DesktopWidget.qml d=$Q/modules/desktop/DesktopIcons.qml
    for t in calendar media apps; do grep -q "type: \"$t\"" "$d"; grep -q "w.type === \"$t\"" "$w"; done
    grep -q 'NumberAnimation on pop' "$w"
}

@test "personalización: rebote, agrandar íconos del dock y claridad del cristal" {
    grep -q 'property bool bounce: true' "$Q/services/Settings.qml"
    grep -q 'property bool magnify: true' "$Q/services/Settings.qml"
    grep -q 'property real glassClarity: 0.84' "$Q/services/Settings.qml"
    grep -q 'readonly property int easeOpen' "$Q/services/Theme.qml"
    grep -q 'Settings.set("windows", "bounce", c)' "$Q/modules/personalize/WindowsPage.qml"
    grep -q 'Settings.set("dock", "magnify", c)' "$Q/modules/personalize/TaskbarPage.qml"
    grep -q 'Settings.set("appearance", "glassClarity", v)' "$Q/modules/personalize/ColorsPage.qml"
}

@test "colores de botones de ventana y de éxito salen de Theme (sin hex sueltos)" {
    ! grep -rqE '"#(FF5F57|FEBC2E|28C840|3DDC84)"' "$Q/modules" "$Q/components" || false
}

@test "menús de clic derecho (escritorio y lanzador) se acomodan con su alto real y no quedan bajo el dock" {
    local d=$Q/modules/desktop/DesktopIcons.qml
    grep -q 'menuAt = Qt.point(x, y);' "$d"
    grep -q 'readonly property int bottomGap' "$d"
    ! grep -q 'card.height - appMenu.height - 10));' "$Q/modules/launcher/Launcher.qml" || false
}

@test "widgets: al mover uno no rebotan todos (solo el recién agregado)" {
    grep -q 'readonly property bool fresh' "$Q/modules/desktop/DesktopWidget.qml"
    grep -q 'running: w.fresh' "$Q/modules/desktop/DesktopWidget.qml"
}

@test "fecha de la barra: abre su calendario al lado; isla como manilla; ajustes del reloj; ayuda tras la «i»" {
    grep -q 'onClicked: Shell.toggleCalendar("right")' "$Q/modules/bar/Clock.qml"
    grep -q 'onClicked: Shell.toggleCalendar("center")' "$Q/modules/bar/CenterClock.qml"
    grep -q 'CalendarPopup {}' "$Q/shell.qml"
    [ -f "$Q/components/MonthCalendar.qml" ]
    grep -q 'text: "Abrir el panel"' "$Q/modules/island/Island.qml"
    grep -q 'text: "Ajustes del reloj"' "$Q/modules/desktop/DesktopIcons.qml"
    grep -q 'property bool helpOpen: false' "$Q/modules/personalize/OptionRow.qml"
}

@test "wifi: al conectar con contraseña el campo queda bloqueado y el botón dice «Conectando…»" {
    V="$Q/modules/controlcenter/WifiView.qml"
    grep -q 'readonly property bool busy: Net.connecting && Net.pendingSsid !== ""' "$V"
    grep -q 'enabled: !pwBox.busy' "$V"
    grep -q 'text: pwBox.busy ? "Conectando…" : "Conectar"' "$V"
    # el panel no se cierra al pulsar Enter: se cierra al conectar
    grep -q 'net.connectWithPsk(password);' "$Q/services/Net.qml"
}

@test "widgets: zoom desde bordes y esquinas, asas solo con hover y sin fijar, y Fijar/Desfijar en el menú" {
    W="$Q/modules/desktop/DesktopWidget.qml"
    grep -q 'readonly property bool pinned: data_.pinned ?? false' "$W"
    grep -q 'readonly property bool showHandles: !w.pinned && (hov.hovered' "$W"
    grep -q 'w.save({ zoom: z, x: fx, y: fy });' "$W"
    grep -q 'enabled: !w.pinned && !w.resizing' "$W"
    grep -q '"Desfijar widget" : "Fijar widget"' "$Q/modules/desktop/DesktopIcons.qml"
}

@test "Archivos: la carpeta se pide a 64 px en el dock y el menú (la verde, no el contorno de panel)" {
    grep -q 'readonly property bool bigArt: root.iconName === "folder"' "$Q/components/AppIcon.qml"
    grep -q 'sourceSize: Qt.size(64, 64)' "$Q/components/AppIcon.qml"
}
