#!/usr/bin/env bats
# Mejoras del escritorio (lo que traen las distros grandes): centro de control, atajos, capturas, portapapeles,
# luz nocturna, Bluetooth, actualizaciones y bienvenida.
# Ejecutar dentro de WSL como builder, desde la raíz del repo:  bats tests/desktop/

setup() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    R=pkgs/ranitax-desktop/root
    H=$R/etc/skel/.config/hypr/hyprland.lua
    W=$R/etc/skel/.config/waybar/config.jsonc
    mkdir -p "$BATS_TEST_TMPDIR/bin"
    export PATH="$BATS_TEST_TMPDIR/bin:$PATH"
}

stub() {  # <nombre> <cuerpo>
    printf '#!/usr/bin/env bash\n%s\n' "$2" > "$BATS_TEST_TMPDIR/bin/$1"
    chmod +x "$BATS_TEST_TMPDIR/bin/$1"
}

@test "los scripts nuevos pasan shellcheck" {
    # solo los de shell (ranitax-menu es Python)
    local f scripts=()
    for f in $R/usr/bin/ranitax-* $R/usr/lib/ranitax/*; do
        head -1 "$f" | grep -qE '^#!.*(ba|da|k)?sh\b' && scripts+=("$f")
    done
    [ "${#scripts[@]}" -gt 5 ]
    run shellcheck "${scripts[@]}"
    echo "$output"
    [ "$status" -eq 0 ]
}

@test "todo ranitax-* que usan Hyprland, Waybar y los menús existe en el paquete" {
    # Sin las líneas de comentario (nombran paquetes como ranitax-settings, que no son programas).
    # Sin las reglas de capa: nombran las capas de la interfaz (ranitax-barra, ranitax-fondo…), no programas.
    for n in $(cat "$H" "$W" $R/usr/bin/ranitax-* | grep -vE '^[[:space:]]*(#|--)' | grep -v 'layer_rule' | grep -oE 'ranitax-[a-z-]+' | sort -u); do
        # ranitax-install y ranitax-live-cerrar-sesion son del live; ranitax-igpu/dgpu son enlaces de /dev/dri y ranitax-gpu una regla udev: no son programas.
        case $n in ranitax-install|ranitax-live-cerrar-sesion|ranitax-igpu|ranitax-dgpu|ranitax-gpu) continue ;; esac
        # los de la interfaz (ranitax-tema, ranitax-wm, ranitax-centro) vienen en el paquete ranitax-interfaz
        [ -f "$R/usr/bin/$n" ] || [ -f "$R/usr/lib/ranitax/$n" ] || [ -f "pkgs/ranitax-interfaz/bin/$n" ] || [ -f "pkgs/ranitax-interfaz/tema/$n" ]             || { echo "falta usr/bin/$n"; return 1; }
    done
}

@test "los programas que lanzan los menús están en depends" {
    deps=$(sed -n '/^depends=(/,/^)/p' pkgs/ranitax-desktop/PKGBUILD)
    for p in nm-connection-editor blueman gnome-disk-utility baobab btrfs-assistant satty cliphist \
             hyprsunset nwg-displays rofi-emoji playerctl pacman-contrib gvfs loupe celluloid papers \
             gnome-text-editor gnome-calculator file-roller; do
        grep -q "'$p'" <<<"$deps" || { echo "falta en depends: $p"; return 1; }
    done
}

@test "atajos: Super+I ajustes, Super+A centro de control, Super+V portapapeles, Super+F1 atajos, Alt+Tab y capturas" {
    grep -Fq 'hl.bind(mod .. " + I", hl.dsp.exec_cmd("ranitax-centro ajustes"))' "$H"
    grep -Fq 'hl.bind(mod .. " + A", shell("controlCenter"))' "$H"
    grep -Fq 'hl.bind(mod .. " + V", shell("clipboard"))' "$H"
    grep -Fq 'hl.bind(mod .. " + F1", hl.dsp.exec_cmd("ranitax-keys"))' "$H"
    grep -Fq 'hl.bind("ALT + Tab"' "$H"
    grep -Fq 'hl.bind("Print", hl.dsp.exec_cmd("ranitax-screenshot zona"))' "$H"
    grep -Fq 'hl.bind("SHIFT + Print", hl.dsp.exec_cmd("ranitax-screenshot completa"))' "$H"
}

@test "la chuleta de atajos coincide con los atajos de Hyprland" {
    for k in "Super + I" "Super + V" "Super + T" "Super + L" "Alt + Tab" "Super + Shift + S"; do
        grep -qF "$k" $R/usr/bin/ranitax-keys || { echo "falta en la chuleta: $k"; return 1; }
    done
}

@test "waybar-updates: JSON válido al día y con pendientes" {
    stub checkupdates 'exit 2'
    stub flatpak 'exit 0'
    run bash $R/usr/lib/ranitax/waybar-updates
    jq -e '.class == "aldia"' <<<"$output"
    stub checkupdates 'printf "a 1 -> 2\nb 1 -> 2\n"'
    stub flatpak 'echo org.x.App'
    run bash $R/usr/lib/ranitax/waybar-updates
    jq -e '.text == "󰚰 3" and .class == "pendientes"' <<<"$output"
}

@test "luz nocturna: status devuelve JSON para Waybar" {
    stub pgrep 'exit 1'
    run bash $R/usr/bin/ranitax-nightlight status
    jq -e '.class == "off"' <<<"$output"
    stub pgrep 'exit 0'
    run bash $R/usr/bin/ranitax-nightlight status
    jq -e '.class == "on"' <<<"$output"
}

@test "la bienvenida no aparece en el USB en vivo ni tras marcarla como vista" {
    stub rofi 'echo LLAMADO >> "$BATS_TEST_TMPDIR/rofi"; exit 1'
    export XDG_CONFIG_HOME=$BATS_TEST_TMPDIR/cfg
    mkdir -p "$XDG_CONFIG_HOME/ranitax"
    touch "$XDG_CONFIG_HOME/ranitax/bienvenida-vista"
    run bash $R/usr/bin/ranitax-welcome
    [ "$status" -eq 0 ]
    [ ! -e "$BATS_TEST_TMPDIR/rofi" ]
    rm "$XDG_CONFIG_HOME/ranitax/bienvenida-vista"
    [[ -d /run/archiso ]] || { run bash $R/usr/bin/ranitax-welcome; [ -e "$BATS_TEST_TMPDIR/rofi" ]; }
}

@test "Waybar: módulos nuevos declarados y con su configuración" {
    for m in custom/updates idle_inhibitor custom/nightlight bluetooth mpris custom/control; do
        jq -e --arg m "$m" '(."modules-right" + ."modules-center" | index($m)) and has($m)' "$W" >/dev/null ||
            { echo "falta $m"; return 1; }
    done
}

@test "apps por defecto: imágenes, vídeo, PDF, texto y comprimidos" {
    f=$R/etc/skel/.config/mimeapps.list
    grep -qx 'image/png=org.gnome.Loupe.desktop' "$f"
    grep -qx 'video/mp4=io.github.celluloid_player.Celluloid.desktop' "$f"
    grep -qx 'application/pdf=org.gnome.Papers.desktop' "$f"
    grep -qx 'text/plain=org.gnome.TextEditor.desktop' "$f"
    grep -qx 'application/zip=org.gnome.FileRoller.desktop' "$f"
}

@test "fondo: si hyprpaper no arranca (gráficas virtuales) usa swaybg con la misma imagen" {
    export XDG_CONFIG_HOME=$BATS_TEST_TMPDIR/cfg RANITAX_WALLPAPER_WAIT=1
    mkdir -p "$XDG_CONFIG_HOME/hypr"
    img=$BATS_TEST_TMPDIR/fondo.png; touch "$img"
    printf 'wallpaper {\n    monitor =\n    path = %s\n}\n' "$img" > "$XDG_CONFIG_HOME/hypr/hyprpaper.conf"
    stub pkill 'exit 0'
    stub hyprpaper 'exit 1'
    stub swaybg 'echo "swaybg $*" > "$BATS_TEST_TMPDIR/swaybg"'
    run bash $R/usr/bin/ranitax-wallpaper-start
    [ "$(cat "$BATS_TEST_TMPDIR/swaybg")" = "swaybg -m fill -i $img" ]
}

@test "fondo: si hyprpaper funciona no arranca swaybg" {
    export XDG_CONFIG_HOME=$BATS_TEST_TMPDIR/cfg RANITAX_WALLPAPER_WAIT=1
    stub pkill 'exit 0'
    stub hyprpaper 'sleep 5'
    stub swaybg 'touch "$BATS_TEST_TMPDIR/swaybg"'
    run bash $R/usr/bin/ranitax-wallpaper-start
    [ "$status" -eq 0 ]
    [ ! -e "$BATS_TEST_TMPDIR/swaybg" ]
    # Lo usa la interfaz clásica (ranitax-shell cuando Quickshell no arranca).
    grep -q '^    ranitax-wallpaper-start &$' $R/usr/bin/ranitax-shell
}

@test "módulo de GPU: sin NVIDIA no muestra nada; con NVIDIA dormida dice Radeon" {
    stub supergfxctl 'echo Hybrid'
    export RANITAX_ROOT=$BATS_TEST_TMPDIR/r
    mkdir -p "$RANITAX_ROOT/sys/bus/pci/devices/0000:00:02.0"
    echo 0x15ad > "$RANITAX_ROOT/sys/bus/pci/devices/0000:00:02.0/vendor"
    echo 0x030000 > "$RANITAX_ROOT/sys/bus/pci/devices/0000:00:02.0/class"
    run sh $R/usr/lib/ranitax/waybar-gpu
    [ -z "$output" ]
    d=$RANITAX_ROOT/sys/bus/pci/devices/0000:01:00.0; mkdir -p "$d/power"
    echo 0x10de > "$d/vendor"; echo 0x030200 > "$d/class"; echo suspended > "$d/power/runtime_status"
    run sh $R/usr/lib/ranitax/waybar-gpu
    jq -e '.class == "radeon"' <<<"$output"
}
