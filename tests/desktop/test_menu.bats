#!/usr/bin/env bats
# Limpieza del menú: ranitax-menu genera copias corregidas de los .desktop en /usr/local/share/applications.
# Ejecutar dentro de WSL como builder, desde la raíz del repo:  bats tests/desktop/test_menu.bats

setup() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    D=pkgs/ranitax-desktop/root
    MENU=$PWD/$D/usr/lib/ranitax/ranitax-menu
    export RANITAX_ROOT="$BATS_TEST_TMPDIR/root"
    SRC=$RANITAX_ROOT/usr/share/applications
    DST=$RANITAX_ROOT/usr/local/share/applications
    CONF=$RANITAX_ROOT/usr/share/ranitax/menu.conf
    mkdir -p "$SRC" "$(dirname "$CONF")"
    cat > "$SRC/vim.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Vim
Exec=vim %F
EOF
    cat > "$SRC/thunar-settings.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=File Manager Preferences
Name[es]=Preferencias de Thunar
Name[en_GB]=File Manager Preferences
Name[es_ES]=Preferencias de Thunar
Exec=thunar-settings
Icon=org.xfce.thunar

[Desktop Action ventana]
Name=Nueva ventana
Exec=thunar-settings --nueva
EOF
}

run_menu() { run python3 "$MENU"; }

@test "ocultar crea una copia con NoDisplay=true y el resto igual" {
    echo 'ocultar vim.desktop' > "$CONF"
    run_menu
    [ "$status" -eq 0 ]
    grep -qx 'NoDisplay=true' "$DST/vim.desktop"
    grep -qx 'Exec=vim %F' "$DST/vim.desktop"
}

@test "nombre deja solo Name y Name[es] con el texto nuevo y conserva las acciones" {
    echo 'nombre thunar-settings.desktop Configuración del explorador de archivos' > "$CONF"
    run_menu
    [ "$status" -eq 0 ]
    f=$DST/thunar-settings.desktop
    grep -qx 'Name=Configuración del explorador de archivos' "$f"
    grep -qx 'Name\[es\]=Configuración del explorador de archivos' "$f"
    ! grep -q 'Name\[en_GB\]' "$f"
    ! grep -q 'Name\[es_ES\]' "$f"
    grep -qx '\[Desktop Action ventana\]' "$f"
    grep -qx 'Name=Nueva ventana' "$f"
}

@test "icono cambia Icon=" {
    echo 'icono vim.desktop gvim-rana' > "$CONF"
    run_menu
    grep -qx 'Icon=gvim-rana' "$DST/vim.desktop"
}

@test "varias reglas para el mismo archivo se combinan" {
    printf 'nombre vim.desktop Editor Vim\nicono vim.desktop editor\n' > "$CONF"
    run_menu
    grep -qx 'Name=Editor Vim' "$DST/vim.desktop"
    grep -qx 'Icon=editor' "$DST/vim.desktop"
}

@test "regla para un programa no instalado se ignora sin error" {
    printf 'ocultar no-existe.desktop\nocultar vim.desktop\n' > "$CONF"
    run_menu
    [ "$status" -eq 0 ]
    [ ! -e "$DST/no-existe.desktop" ]
    [ -e "$DST/vim.desktop" ]
}

@test "si el programa se desinstala o sale de la lista, su copia se borra" {
    echo 'ocultar vim.desktop' > "$CONF"
    run_menu
    [ -e "$DST/vim.desktop" ]
    rm "$SRC/vim.desktop"
    run_menu
    [ ! -e "$DST/vim.desktop" ]
    echo 'ocultar thunar-settings.desktop' > "$CONF"; run_menu
    [ -e "$DST/thunar-settings.desktop" ]
    : > "$CONF"; run_menu
    [ ! -e "$DST/thunar-settings.desktop" ]
}

@test "no borra .desktop ajenos que alguien puso a mano en la carpeta" {
    mkdir -p "$DST"
    printf '[Desktop Entry]\nName=Mío\n' > "$DST/mio.desktop"
    : > "$CONF"
    run_menu
    [ -e "$DST/mio.desktop" ]
}

@test "una línea mal escrita avisa por stderr, sale 0 y aplica las demás" {
    printf 'esconder vim.desktop\nocultar\nocultar vim.desktop\n' > "$CONF"
    run --separate-stderr python3 "$MENU"
    [ "$status" -eq 0 ]
    [[ $stderr == *"esconder"* ]]
    grep -qx 'NoDisplay=true' "$DST/vim.desktop"
}

@test "menu.conf trae todas las reglas aprobadas" {
    c=$D/usr/share/ranitax/menu.conf
    for f in lftp nvtop vim qv4l2 qvidcap rofi rofi-theme-selector stoken-gui stoken-gui-small winetricks xgps \
             xgpsspeed calamares lstopo xfce4-about thunar-bulk-rename thunar-volman-settings kvantummanager qt6ct \
             blueman-adapters; do
        grep -qx "ocultar $f.desktop" "$c"
    done
    grep -qx 'nombre thunar-settings.desktop Configuración del explorador de archivos' "$c"
    grep -qx 'nombre thunar.desktop Archivos' "$c"
    grep -qx 'nombre org.gnome.FileRoller.desktop Archivos comprimidos' "$c"
    grep -qx 'nombre nwg-displays.desktop Pantallas' "$c"
    grep -qx 'nombre blueman-manager.desktop Bluetooth' "$c"
    grep -qx 'nombre nm-connection-editor.desktop Red (avanzado)' "$c"
    grep -qx 'nombre org.gnome.Software.desktop Ribbit Store' "$c"
    ! grep -qE ' (localsend|net\.lutris\.Lutris|io\.missioncenter\.MissionCenter|mpv|steam|ranitax-install)\.desktop' "$c"
}

@test "el gancho corre tras la transacción por .desktop y por menu.conf" {
    h=$D/usr/share/libalpm/hooks/90-ranitax-menu.hook
    [ "$(grep -c '^\[Trigger\]' "$h")" -eq 2 ]
    grep -qx 'Target = usr/share/applications/\*.desktop' "$h"
    grep -qx 'Target = usr/share/ranitax/menu.conf' "$h"
    grep -qx 'When = PostTransaction' "$h"
    grep -qx 'Exec = /usr/lib/ranitax/ranitax-menu' "$h"
}
