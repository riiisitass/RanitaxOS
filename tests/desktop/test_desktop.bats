#!/usr/bin/env bats
# Task 7: ranitax-desktop.
# Ejecutar dentro de WSL como builder, desde la raíz del repo:  bats tests/desktop/
# El test del paquete construido necesita antes scripts/build-repo.sh.

setup() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    R=pkgs/ranitax-desktop/root
    SK=$R/etc/skel/.config
    LAUNCH=$PWD/$R/usr/bin/ranitax-hypr-launch
    export RANITAX_ROOT="$BATS_TEST_TMPDIR/root"
    mkdir -p "$RANITAX_ROOT/dev/dri"
    # Stubs que imprimen AQ_DRM_DEVICES en vez de arrancar Hyprland (copiados a ext4 para poder hacer chmod).
    mkdir -p "$BATS_TEST_TMPDIR/bin"
    for n in Hyprland start-hyprland; do
        printf '#!/bin/sh\necho "%s AQ=${AQ_DRM_DEVICES-<sin>}"\n' "$n" > "$BATS_TEST_TMPDIR/bin/$n"
    done
    # systemd-detect-virt falso: imprime STUB_VIRT (por defecto "none", como en un equipo real, y sale 1).
    printf '#!/bin/sh\necho "${STUB_VIRT:-none}"\n[ "${STUB_VIRT:-none}" = none ] && exit 1\nexit 0\n' \
        > "$BATS_TEST_TMPDIR/bin/systemd-detect-virt"
    chmod +x "$BATS_TEST_TMPDIR"/bin/*
    export PATH="$BATS_TEST_TMPDIR/bin:$PATH"
    unset AQ_DRM_DEVICES RANITAX_APPS_GL_SOFTWARE LIBGL_ALWAYS_SOFTWARE RANITAX_VIRTUALBOX
}

# Stub de start-hyprland que muestra las variables de GL que recibe Hyprland.
stub_gl() {
    printf '#!/bin/sh\necho "SW=${RANITAX_APPS_GL_SOFTWARE-<sin>} LIBGL=${LIBGL_ALWAYS_SOFTWARE-<sin>} VB=${RANITAX_VIRTUALBOX-<sin>}"\n' \
        > "$BATS_TEST_TMPDIR/bin/start-hyprland"
}

@test "en VirtualBox pide GL por software para las apps (el 3D de VirtualBox tumba kitty y la VM)" {
    stub_gl
    STUB_VIRT=oracle run "$LAUNCH"
    [ "$output" = "SW=1 LIBGL=<sin> VB=1" ]
}

@test "fuera de VirtualBox no toca el GL (equipo real, KVM, WSL)" {
    stub_gl
    for v in none kvm wsl vmware; do
        STUB_VIRT=$v run "$LAUNCH"
        [ "$output" = "SW=<sin> LIBGL=<sin> VB=<sin>" ]
    done
}

@test "hyprland.lua activa LIBGL_ALWAYS_SOFTWARE solo si el lanzador lo pide" {
    grep -qxF 'if os.getenv("RANITAX_APPS_GL_SOFTWARE") == "1" then hl.env("LIBGL_ALWAYS_SOFTWARE", "1") end' \
        $SK/hypr/hyprland.lua
    # y nunca sin condición
    ! grep -E '^hl\.env\("LIBGL_ALWAYS_SOFTWARE"' $SK/hypr/hyprland.lua
}

@test "escala 1 hasta 1440p (1080p ya no queda en 1280x720), 1.25/1.5 solo en HiDPI y siempre 1 en VirtualBox" {
    f=$SK/hypr/hyprland.lua
    grep -qxF 'hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })' "$f"
    [ "$(grep -c '^hl\.monitor(' "$f")" -eq 1 ]
    ! grep -q 'scale = "auto"' "$f"
    grep -qF 'if os.getenv("RANITAX_VIRTUALBOX") == "1" or not m or not m.height then return 1 end' "$f"
    grep -qF 'if m.height >= 2160 then return 1.5 end' "$f"
    grep -qF 'if m.height > 1440 then return 1.25 end' "$f"
    grep -qF 'hl.on("monitor.added", escalar)' "$f"
}

@test "ranitax-hypr-launch sin enlaces no exporta AQ_DRM_DEVICES" {
    run "$LAUNCH"
    [ "$output" = "start-hyprland AQ=<sin>" ]
}

@test "solo con igpu exporta solo igpu" {
    touch "$RANITAX_ROOT/dev/dri/ranitax-igpu"
    run "$LAUNCH"
    [ "$output" = "start-hyprland AQ=/dev/dri/ranitax-igpu" ]
}

@test "con los dos los pone en el orden igpu:dgpu" {
    touch "$RANITAX_ROOT/dev/dri/ranitax-dgpu" "$RANITAX_ROOT/dev/dri/ranitax-igpu"
    run "$LAUNCH"
    [ "$output" = "start-hyprland AQ=/dev/dri/ranitax-igpu:/dev/dri/ranitax-dgpu" ]
}

@test "solo con dgpu exporta solo dgpu" {
    touch "$RANITAX_ROOT/dev/dri/ranitax-dgpu"
    run "$LAUNCH"
    [ "$output" = "start-hyprland AQ=/dev/dri/ranitax-dgpu" ]
}

@test "sin start-hyprland usa Hyprland" {
    rm "$BATS_TEST_TMPDIR/bin/start-hyprland"
    # PATH solo con los stubs (el start-hyprland real está en /usr/bin); bash se llama por su ruta.
    PATH="$BATS_TEST_TMPDIR/bin" run /usr/bin/bash "$LAUNCH"
    [ "$output" = "Hyprland AQ=<sin>" ]
}

@test "la sesión ranitax.desktop lanza ranitax-hypr-launch" {
    grep -qx 'Exec=/usr/bin/ranitax-hypr-launch' $R/usr/share/wayland-sessions/ranitax.desktop
}

@test "LibreWolf es el navegador por defecto" {
    for t in x-scheme-handler/http x-scheme-handler/https text/html; do
        grep -qx "$t=librewolf.desktop" $SK/mimeapps.list || { echo "falta $t"; return 1; }
    done
    # Sin políticas en /etc: reemplazarían las de privacidad de LibreWolf en vez de sumarse.
    [ ! -e $R/etc/librewolf ]
}

@test "LibreWolf usa la barra del sistema (hyprbars minimiza; Hyprland 0.57 ignora su botón propio)" {
    grep -qx 'pref("browser.tabs.inTitlebar", 0);' $R/usr/lib/librewolf/defaults/pref/ranitax.js
    ! grep -q '|librewolf|' pkgs/ranitax-interfaz/tema/ranitax-tema || false
    ! grep -q '|librewolf|' pkgs/ranitax-interfaz/bin/ranitax-wm || false
    grep -q 'exec_cmd("ranitax-librewolf")' $SK/hypr/hyprland.lua
}

@test "LibreWolf no muestra al primer inicio el aviso modal de páginas en inglés" {
    grep -qx 'pref("privacy.spoof_english", 1);' $R/usr/lib/librewolf/defaults/pref/ranitax.js
}

@test "Lutris y Heroic usan la gráfica dedicada con las claves verificadas" {
    run python3 -c 'import json,sys; d=json.load(open(sys.argv[1]))["defaultSettings"]; assert d["nvidiaPrime"] is True and d["winePrefix"]; w=d["wineVersion"]; assert w["type"] == "proton" and w["bin"].endswith("/proton-cachyos-slr/proton")' $SK/heroic/config.json
    [ "$status" -eq 0 ]
    grep -A1 '^system:' $SK/lutris/system.yml | grep -q 'prefix_command: ranitax-dgpu-run'
}

@test "autostart de steam dgpu y Hyprland arranca el autostart XDG" {
    grep -qx 'Exec=ribbit steam dgpu --quiet' $R/etc/xdg/autostart/ranitax-steam-dgpu.desktop
    grep -q 'xdg-desktop-autostart.target' $SK/hypr/hyprland.lua
}

@test "atajos fijos del plan" {
    f=$SK/hypr/hyprland.lua
    grep -Fq 'hl.bind(mod .. " + SUPER_L", shell("launcher"), { release = true })' "$f"
    grep -Fq 'hl.bind(mod .. " + Return", hl.dsp.exec_cmd(terminal))' "$f"
    grep -Fq 'hl.bind(mod .. " + E", hl.dsp.exec_cmd(files))' "$f"
    grep -Fq 'hl.bind(mod .. " + L", hl.dsp.exec_cmd("loginctl lock-session"))' "$f"
    grep -Fq 'hl.bind(mod .. " + Q", hl.dsp.window.close())' "$f"
    grep -Fq 'hl.bind("XF86Launch4", hl.dsp.exec_cmd("/usr/lib/ranitax/ranitax-ventilador"))' "$f"
}

@test "MangoHud oculto al inicio con Shift_R+F12" {
    f=$SK/MangoHud/MangoHud.conf
    grep -qx 'toggle_hud=Shift_R+F12' "$f"
    grep -qx 'no_display' "$f"
}

@test "la configuración pasa validate.sh" {
    run bash tests/config/validate.sh
    echo "$output"
    [ "$status" -eq 0 ]
    [[ $output == *"OK    hyprland"* && $output == *"OK    waybar"* && $output == *"OK    rofi"* ]]
    # Ninguna comprobación se salta en silencio: udev y la paleta de los dotfiles de /etc/skel/.config también corren.
    [[ $output == *"OK    udev"* && $output == *"OK    paleta pkgs/ranitax-desktop/root/etc/skel/.config/kitty/kitty.conf"* ]]
}

@test "el paquete construido trae la sesión y /etc/skel y nada en /home" {
    pkg=$(ls /srv/ranitax-repo/ranitax-desktop-*.pkg.tar.zst | sort -V | tail -1)
    [ -n "$pkg" ]
    run bsdtar -tvf "$pkg"
    [[ $output == *"-rwxr-xr-x"*"usr/bin/ranitax-hypr-launch"* ]]
    [[ $output == *"etc/skel/.config/hypr/hyprland.lua"* ]]
    ! grep -q ' home/' <<<"$output" || false
}
