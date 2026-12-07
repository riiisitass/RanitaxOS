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
    grep -q 'visible: Net.status !== "" && (Net.statusError || Net.demo || (Net.hasDevice && Net.wifiEnabled))' "$Q/modules/controlcenter/WifiView.qml"
    grep -q 'text: "Reintentar"' "$Q/modules/controlcenter/WifiView.qml"
}

@test "ventanas: Thunar, Sober y Flatpaks sin CSD reciben barra de título en Wm y ranitax-tema" {
    grep -q 'def ensure_hyprbars_loaded' "$T"
    for pat in 'org\.xfce\..*' 'org\.vinegarhq\.Sober' 'space\.bigrat\.mocktail'; do
        grep -qF "$pat" "$T"
        grep -qF "$pat" "$Q/services/Wm.qml"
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
    grep -q 'Apps.iconPathFor(root.name)' "$Q/components/AppIcon.qml"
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
    grep -q 'Shell.desktopClockVisibleOn' "$Q/modules/bar/SystemArea.qml"
}

@test "xwayland y electron: Wayland nativo y force_zero_scaling en skel, launch y tema" {
    grep -q 'ELECTRON_OZONE_PLATFORM_HINT' "$D/etc/skel/.config/hypr/hyprland.lua"
    grep -q 'ELECTRON_OZONE_PLATFORM_HINT' "$D/usr/bin/ranitax-hypr-launch"
    grep -q 'ELECTRON_OZONE_PLATFORM_HINT' "$T"
    grep -q 'xwayland = { force_zero_scaling = true }' "$T"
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
