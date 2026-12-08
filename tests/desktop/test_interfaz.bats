#!/usr/bin/env bats
# Interfaz de RanitaxOS: piezas, marca, IPC, arranque y respaldo.
# Ejecutar dentro de WSL como builder, desde la raíz del repo:  bats tests/desktop/

setup() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    R=pkgs/ranitax-desktop/root
    I=pkgs/ranitax-interfaz
    Q=$I/files/ranitax
    H=$R/etc/skel/.config/hypr/hyprland.lua
    BIN=$BATS_TEST_TMPDIR/bin
    mkdir -p "$BIN" "$BATS_TEST_TMPDIR/run" "$BATS_TEST_TMPDIR/state/ranitax"
    export PATH=$BIN:$PATH XDG_RUNTIME_DIR=$BATS_TEST_TMPDIR/run XDG_STATE_HOME=$BATS_TEST_TMPDIR/state
    stub ranitax-tema 'echo apply >> "$BATS_TEST_TMPDIR/tema"'
}

stub() { printf '#!/bin/sh\n%s\n' "$2" > "$BIN/$1"; chmod +x "$BIN/$1"; }

@test "la interfaz trae sus piezas, la licencia GPL y los créditos" {
    for f in shell.qml services/Shell.qml services/Settings.qml services/Theme.qml assets/marca.svg assets/marca-ranitax.svg; do
        [ -f "$Q/$f" ] || { echo "falta $f"; return 1; }
    done
    grep -q 'GNU GENERAL PUBLIC LICENSE' "$I/LICENSE"
    [ -s "$I/CREDITOS.md" ]
    grep -q "license=('GPL-3.0-or-later' 'Apache-2.0')" "$I/PKGBUILD"
}

@test "siete estilos: Ranitax primero y los seis de fábrica" {
    run bash -c "ls $Q/styles | sort"
    [ "$output" = "$(printf '%s\n' 0-ranitax.json 1-noche.json 2-clasico.json 3-moderno.json 4-muelle.json 5-gamer.json 6-minimal.json)" ]
    for f in "$Q"/styles/*.json; do python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$f"; done
}

@test "todos los estilos conservan el logo, los íconos, el acento y los fondos de RanitaxOS" {
    grep -q 'charca.png' "$Q/styles/0-ranitax.json"
    grep -qF 'readonly property string mark: Quickshell.shellDir + "/assets/marca-ranitax.svg"' "$Q/services/Theme.qml"
    ! grep -q 'marca.svg' "$Q/services/Theme.qml" || false
    ! grep -qiE '"accent"|papirus' "$Q"/styles/[1-6]-*.json || false
    grep -q 'accent: "#84B98E"' "$Q/services/Settings.qml"
    ! grep -q 'iconTheme = "papirus"' "$Q/services/Settings.qml" || false
}

@test "identidad propia en interfaz, estilos y pack de sonidos" {
    grep -q 'noche: sysWalls + "/noche.png"' "$Q/services/Settings.qml"
    grep -q 'noche: "Noche"' "$Q/modules/personalize/Home.qml"
    grep -q 'property string pack: "ranitax"' "$Q/services/Settings.qml"
    grep -q 'id: "ranitax"' "$Q/services/Sounds.qml"
    ! grep -q 'Assistant {}' "$Q/shell.qml" || false
    grep -rq '"ranitax:live"' "$Q"
}

@test "cada llamada por IPC de Hyprland y de los scripts existe en la interfaz" {
    llamadas=$(grep -ohE 'qs -c ranitax ipc call [a-zA-Z]+( [a-zA-Z]+)?' "$H" $R/usr/bin/ranitax-* $I/bin/* | sort -u)
    [ -n "$llamadas" ]
    while read -r _ _ _ _ _ target fn; do
        grep -rq "target: \"$target\"" "$Q" || { echo "sin IpcHandler: $target"; return 1; }
        [ -z "$fn" ] || grep -rqE "function $fn\(" "$Q" || { echo "sin función: $target $fn"; return 1; }
    done <<< "$llamadas"
    # los atajos de Hyprland usan shell(<función>)
    for fn in $(grep -oE 'shell\("[a-zA-Z]+"\)' "$H" | sed -E 's/shell\("([a-zA-Z]+)"\)/\1/' | sort -u); do
        grep -qE "function $fn\(" "$Q/services/Shell.qml" || { echo "sin función shell.$fn"; return 1; }
    done
}

@test "Hyprland arranca ranitax-shell, carga el estilo de ranitax-tema y ya no usa swayosd" {
    grep -Fq 'hl.exec_cmd("ranitax-shell")' "$H"
    ! grep -Eq 'hl\.exec_cmd\("(waybar|swaync|swayosd-server)"\)' "$H" || false
    grep -Fq '/ranitax/hyprland-tema.lua")' "$H"
    ! grep -q 'swayosd-client' "$H" || false
    grep -q "'ranitax-interfaz'" pkgs/ranitax-desktop/PKGBUILD
}

@test "ranitax-shell: aplica el estilo, usa los íconos que anotó ranitax-tema y si Quickshell termina bien, sale" {
    echo WhiteSur-green-dark > "$XDG_STATE_HOME/ranitax/icon-theme"
    stub qs 'echo "$QS_ICON_THEME" > "$BATS_TEST_TMPDIR/iconos"; exit 0'
    stub waybar 'touch "$BATS_TEST_TMPDIR/waybar"'
    RANITAX_ESPERA=0 run bash $R/usr/bin/ranitax-shell
    [ "$status" -eq 0 ]
    [ "$(cat "$BATS_TEST_TMPDIR/iconos")" = "WhiteSur-green-dark" ]
    grep -qx apply "$BATS_TEST_TMPDIR/tema"
    [ ! -e "$BATS_TEST_TMPDIR/waybar" ]
}

@test "ranitax-shell --reiniciar: cierra la interfaz y el bucle la vuelve a abrir sin contarlo como caída" {
    stub qs 'case "$1" in
kill) touch "$XDG_RUNTIME_DIR/qs-matado"; exit 0 ;;
esac
n=$(( $(cat "$BATS_TEST_TMPDIR/n" 2>/dev/null || echo 0) + 1 )); echo $n > "$BATS_TEST_TMPDIR/n"
echo "${QT_QUICK_BACKEND:-gpu}" >> "$BATS_TEST_TMPDIR/intentos"
if [ $n -le 3 ]; then ranitax-shell-de-prueba --reiniciar; exit 1; fi
exit 0'
    cp $R/usr/bin/ranitax-shell "$BIN/ranitax-shell-de-prueba"
    RANITAX_ESPERA=0 run timeout 10 bash $R/usr/bin/ranitax-shell
    [ "$status" -eq 0 ]
    [ -e "$XDG_RUNTIME_DIR/qs-matado" ]
    [ "$(grep -cx gpu "$BATS_TEST_TMPDIR/intentos")" -eq 4 ]   # tres reinicios no pasan a software
    [ ! -e "$XDG_RUNTIME_DIR/ranitax-shell.reiniciar" ]
}

@test "ranitax-shell: tras 3 caídas reintenta por software y tras otras 3 abre la interfaz clásica" {
    stub qs 'echo "${QT_QUICK_BACKEND:-gpu}" >> "$BATS_TEST_TMPDIR/intentos"; exit 1'
    stub waybar 'echo waybar >> "$BATS_TEST_TMPDIR/clasica"'
    stub swaync 'echo swaync >> "$BATS_TEST_TMPDIR/clasica"'
    stub ranitax-wallpaper-start 'echo fondo >> "$BATS_TEST_TMPDIR/clasica"'
    stub notify-send 'exit 0'
    RANITAX_ESPERA=0 run timeout 10 bash $R/usr/bin/ranitax-shell
    [ "$status" -eq 0 ]
    [ "$(grep -cx gpu "$BATS_TEST_TMPDIR/intentos")" -eq 3 ]
    [ "$(grep -cx software "$BATS_TEST_TMPDIR/intentos")" -eq 3 ]
    sleep 0.3
    grep -qx waybar "$BATS_TEST_TMPDIR/clasica"
    grep -qx swaync "$BATS_TEST_TMPDIR/clasica"
    grep -qx fondo "$BATS_TEST_TMPDIR/clasica"
}

@test "los menús de Rofi primero intentan el panel de la interfaz" {
    for s in ranitax-control:controlCenter ranitax-power-menu:session ranitax-wallpaper:wallpapers ranitax-clipboard:clipboard; do
        grep -q "qs -c ranitax ipc call shell ${s#*:}" "$R/usr/bin/${s%%:*}" || { echo "${s%%:*} no usa la interfaz"; return 1; }
    done
    grep -q "qs -c ranitax ipc call welcome open" "$R/usr/bin/ranitax-welcome"
}

@test "Charca ya no está: la interfaz vive solo en ranitax-interfaz" {
    [ ! -d "$R/etc/xdg/quickshell/ranitax" ]
}

@test "los archivos que genera ranitax-tema no vienen fijos en el skel (si no, no los podría cambiar)" {
    for f in gtk-3.0/settings.ini gtk-4.0/settings.ini gtk-3.0/gtk.css gtk-4.0/gtk.css qt6ct/qt6ct.conf; do
        [ ! -e "$R/etc/skel/.config/$f" ] || { echo "sobra $f"; return 1; }
    done
    grep -q 'include ranitax-tema.conf' "$R/etc/skel/.config/kitty/kitty.conf"
}

@test "se puede cambiar de estilo sin abrir Personalizar (qs -c ranitax ipc call style apply <id>)" {
    grep -q 'target: "style"' "$Q/services/Settings.qml"
    grep -q 'function apply(id: string)' "$Q/services/Settings.qml"
    grep -q '\^\[a-z0-9_-\]+\$' "$Q/services/Settings.qml"   # el id no puede salir de la carpeta de estilos
}

@test "la interfaz solo usa el perfil ranitax en IPC y conserva LICENSE y CREDITOS.md" {
    ! grep -rnE 'qs -c [a-z]+' "$Q" | grep -v 'qs -c ranitax' || false
    [ -s "$I/LICENSE" ] && [ -s "$I/CREDITOS.md" ]
}

@test "ningún Shape se dibuja con el render por software (Qt se cae: VMs y modo de respaldo)" {
    for f in $(grep -rl "import QtQuick.Shapes" "$Q"); do
        n=$(grep -c "^ *Shape {" "$f"); g=$(grep -c 'visible: Quickshell.env("QT_QUICK_BACKEND") !== "software"' "$f")
        [ "$n" -eq "$g" ] || { echo "$f: $n Shape, $g protegidos"; return 1; }
    done
}

@test "Minimal: barra flotante (no la franja blanca de lado a lado) y cada estilo con su fondo" {
    grep -q '"topBar": { "floating": true' "$Q/styles/6-minimal.json"
    grep -q 'layout: { topBar: { floating: true, showApp: false } }' "$Q/modules/welcome/Welcome.qml"
    for w in 'minimal: sysWalls + "/minimal.png"' 'muelle: sysWalls + "/charca.png"' 'clasico: sysWalls + "/glass.png"'; do
        grep -qF "$w" "$Q/services/Settings.qml" || { echo "falta $w"; return 1; }
    done
    # un fondo propio (fuera de /usr/share/backgrounds/ranitax) no se cambia al elegir estilo
    grep -qF 'String(adapter.appearance.wallpaper).indexOf(sysWalls + "/") === 0' "$Q/services/Settings.qml"
}

@test "Charca viva: fondo vivo propio, sin Shapes ni el átomo, y visible en el selector y en Personalizar" {
    f=$Q/components/LiveWallpaper.qml
    ! grep -q 'import QtQuick.Shapes' "$f"
    ! grep -qiE 'atom|4FD8FF|6A5CFF|B14DFF' "$f"
    grep -q 'marca-ranitax.svg' "$f"
    grep -q 'property bool running' "$f"
    for p in modules/wallpapers/WallpaperPicker.qml modules/personalize/ColorsPage.qml; do
        grep -q 'text: "Charca viva"' "$Q/$p" || { echo "$p sin «Charca viva»"; return 1; }
        ! grep -A2 'id: liveTile' "$Q/$p" | grep -q 'visible: false' || { echo "$p: tile oculto"; return 1; }
    done
}

@test "centro de control: 364 px, botones en Settings.controlCenter.tiles con «Editar» y sin emojis" {
    f=$Q/modules/controlcenter/ControlCenter.qml
    grep -q 'width: 364' "$f"
    grep -q 'columns: 3' "$f"
    grep -q 'Settings.set("controlCenter", "tiles"' "$f"
    grep -q 'property var tiles: \["dark", "dnd", "night", "game", "mode", "tiling", "dynamic", "kbd", "screenshot"\]' "$Q/services/Settings.qml"
    for t in "Modo oscuro" "No molestar" "Luz nocturna" "Modo juego" "Mosaico" "Tema dinámico" "Captura" "Portapapeles" "Fondos" \
             "Ahorro" "Equilibrado" "Rendimiento" "Sin notificaciones"; do
        grep -q "\"$t\"" "$f" || { echo "falta «$t»"; return 1; }
    done
    grep -q '"ranitax-screenshot", "zona"' "$f"
    grep -q 'personalizePage("display")' "$f"
    # cero emojis: nada fuera del plano básico multilingüe ni símbolos pictográficos
    ! grep -P '[\x{1F000}-\x{1FFFF}\x{2600}-\x{27BF}]' "$f" || false
}

@test "un solo reloj arriba: el reloj vive al centro (isla o reloj propio de la barra)" {
    grep -q 'Shell.setIslandClock(screenName, showsClock)' "$Q/modules/island/Island.qml"
    # al cerrarse o cambiar de pantalla la isla suelta el reloj (monitores secundarios)
    grep -q 'Component.onDestruction: Shell.setIslandClock(lastScreen, false)' "$Q/modules/island/Island.qml"
    # sin isla, la barra pone su reloj al centro (Loader: apagado no cuesta nada)
    grep -q 'active: !bar.islandOn && !bar.desktopClock' "$Q/modules/bar/Bar.qml"
    grep -q 'sourceComponent: CenterClock' "$Q/modules/bar/Bar.qml"
    # la derecha solo muestra la hora mientras la isla está ocupada (música, aviso)
    grep -q 'readonly property bool islandBusy: islandOn && !Shell.islandClock' "$Q/modules/bar/Bar.qml"
    grep -q 'clockMode: bar.islandBusy && !bar.desktopClock ? "time" : "none"' "$Q/modules/bar/Bar.qml"
    grep -q 'visible: !root.hideTime' "$Q/modules/bar/Clock.qml"
}

@test "Charca viva: nenúfares de imagen (nenufar.svg) en vez de rectángulos" {
    [ -f "$Q/assets/nenufar.svg" ] && [ -f "$Q/assets/loto.svg" ]
    grep -q 'component LilyPad' "$Q/components/LiveWallpaper.qml"
    python3 tests/config/palette-check.py --css "$Q/assets/nenufar.svg" "$Q/assets/loto.svg"
}

@test "Ola 2: sin Shapes en Splash ni LockSurface, Spin sin FrameAnimation y Welcome/OSD respetan VM y multi-monitor" {
    ! grep -q 'import QtQuick.Shapes' "$Q/modules/Splash.qml"
    ! grep -q 'import QtQuick.Shapes' "$Q/modules/lock/LockSurface.qml"
    ! grep -q 'FrameAnimation' "$Q/modules/Splash.qml"
    ! grep -q 'FrameAnimation' "$Q/components/Spin.qml"
    grep -q 'RANITAX_VIRTUALBOX' "$Q/components/Spin.qml"
    grep -q 'RANITAX_VIRTUALBOX' "$Q/modules/welcome/Welcome.qml"
    grep -q 'Shell.showChromeOn(Wm.screen)' "$Q/modules/osd/Osd.qml"
    ! grep -q 'butterfly' "$Q/modules/Background.qml"
    [ -f "$Q/modules/bar/RanitaxMenu.qml" ]
    grep -q 'function ranitaxMenu()' "$Q/services/Shell.qml"
    grep -q 'component LazyPanel' "$Q/shell.qml"
}

@test "Ola 4: assets y miniaturas referenciadas en QML existen y sin paleta morada en Welcome ni Island" {
    # Cada assets/<archivo> literal referenciado en QML existe en el paquete
    while IFS= read -r rel; do
        [ -f "$Q/$rel" ] || { echo "asset faltante en QML: $rel"; return 1; }
    done < <(grep -rohE 'assets/[a-zA-Z0-9._-]+\.(svg|png|jpg|jpeg|webp)' "$Q" --include='*.qml' | sort -u)

    # Cada /thumbs/<nombre>.jpg literal corresponde a un fondo real en art/ o fondos/
    while IFS= read -r thumb; do
        name=${thumb#/thumbs/}
        base=${name%.jpg}
        [ -f "art/src/backgrounds/$base.png" ] || [ -f "$I/fondos/thumbs/$name" ] || { echo "miniatura faltante: $thumb"; return 1; }
    done < <(grep -rohE '/thumbs/[a-zA-Z0-9._-]+\.jpg' "$Q" --include='*.qml' | sort -u)

    # Cada /animados/thumbs/<nombre>.jpg literal existe en fondos/animados/thumbs/
    while IFS= read -r athumb; do
        name=${athumb#/animados/thumbs/}
        [ -f "$I/fondos/animados/thumbs/$name" ] || { echo "miniatura animada faltante: $athumb"; return 1; }
    done < <(grep -rohE '/animados/thumbs/[a-zA-Z0-9._-]+\.jpg' "$Q" --include='*.qml' | sort -u)

    ! grep -qE '#C5C0FF|#2A1A9A|montanas|serpantium\.jpg' "$Q/modules/welcome/Welcome.qml"
    ! grep -q '#0B0A12' "$Q/modules/island/Island.qml"
}
