#!/usr/bin/env bats
# Funciones de escritorio: monitores que se recuerdan, batería, luz del teclado, Modos, Perfiles,
# widgets, Novedades, Menú Inicio, Pasar desde Windows y el paso «Tus apps» del instalador.
# Ejecutar dentro de WSL como builder, desde la raíz del repo:  bats tests/interfaz/

setup() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    I=pkgs/ranitax-interfaz
    Q=$I/files/ranitax
    P=$Q/modules/personalize
    H=pkgs/ranitax-desktop/root/etc/skel/.config/hypr/hyprland.lua
    C=pkgs/ranitax-installer/root/etc/calamares
    J=pkgs/ranitax-installer/root/usr/lib/calamares/modules/ranitaxapps
    BIN=$BATS_TEST_TMPDIR/bin
    export HOME=$BATS_TEST_TMPDIR/home XDG_STATE_HOME=$BATS_TEST_TMPDIR/home/.local/state LOG=$BATS_TEST_TMPDIR/calls.log
    mkdir -p "$BIN" "$HOME"
    export PATH=$BIN:$PATH
}

stub() { printf '#!/usr/bin/env bash\n%s\n' "$2" > "$BIN/$1"; chmod +x "$BIN/$1"; }

# ------------------------------------------------------------ monitores que se recuerdan

@test "ranitax-monitores guardar: un Lua con modo, posición, escala y giro (sin apagados ni nombres raros)" {
    stub hyprctl 'echo '"'"'[{"name":"eDP-1","width":1920,"height":1080,"refreshRate":144.003,"x":0,"y":0,"scale":1.0,"transform":0},
{"name":"HDMI-A-1","width":2560,"height":1440,"refreshRate":59.95,"x":1920,"y":0,"scale":1.25,"transform":1},
{"name":"DP-2","width":1920,"height":1080,"refreshRate":60,"x":0,"y":0,"scale":1,"disabled":true},
{"name":"x\"; os.execute(1)","width":800,"height":600,"refreshRate":60,"x":0,"y":0,"scale":1}]'"'"
    run python3 $I/bin/ranitax-monitores guardar
    [ "$status" -eq 0 ]
    f=$XDG_STATE_HOME/ranitax/monitores.lua
    grep -qF '["eDP-1"] = { output = "eDP-1", mode = "1920x1080@144.00", position = "0x0", scale = 1, transform = 0 },' "$f"
    grep -qF '["HDMI-A-1"] = { output = "HDMI-A-1", mode = "2560x1440@59.95", position = "1920x0", scale = 1.25, transform = 1 },' "$f"
    ! grep -q 'DP-2\|execute' "$f" || false
    head -3 "$f" | grep -q '^return {'
}

@test "ranitax-monitores: sin Hyprland sale 1 sin tocar nada; olvidar borra el archivo" {
    stub hyprctl 'exit 1'
    run python3 $I/bin/ranitax-monitores guardar
    [ "$status" -eq 1 ]
    [ ! -e "$XDG_STATE_HOME/ranitax/monitores.lua" ]
    mkdir -p "$XDG_STATE_HOME/ranitax"; echo 'return {}' > "$XDG_STATE_HOME/ranitax/monitores.lua"
    run python3 $I/bin/ranitax-monitores olvidar
    [ "$status" -eq 0 ]
    [ ! -e "$XDG_STATE_HOME/ranitax/monitores.lua" ]
    run python3 $I/bin/ranitax-monitores
    [ "$status" -eq 2 ]
}

@test "hyprland.lua carga los monitores guardados y la escala automática no los pisa" {
    grep -q 'pcall(dofile, .*"/ranitax/monitores.lua")' "$H"
    grep -q 'for _, g in pairs(guardados) do pcall(hl.monitor, g) end' "$H"
    grep -q 'if m and m.name and guardados\[m.name\] then return end' "$H"
    grep -q 'ranitax-monitores", "guardar"' "$Q/modules/OutputsWatch.qml"
    grep -q 'OutputsWatch {}' "$Q/shell.qml"
}

# ------------------------------------------------------------ batería y luz del teclado

@test "aviso de batería al 20, 10 y 5 % (urgente desde el 10) y luz del teclado solo si existe" {
    f=$Q/modules/BatteryWatch.qml
    grep -q 'for (const t of \[5, 10, 20\])' "$f"
    grep -q '"-u", t <= 10 ? "critical" : "normal"' "$f"
    grep -q 'BatteryWatch {}' "$Q/shell.qml"
    k=$Q/services/KbdLight.qml
    grep -q "kbd_backlight" "$k"
    grep -q 'target: "kbdlight"' "$k"
    grep -q '.filter(t => t !== "kbd" || KbdLight.available)' "$Q/modules/controlcenter/ControlCenter.qml"
    for t in XF86KbdBrightnessUp XF86KbdBrightnessDown XF86KbdLightOnOff; do
        grep -q "hl.bind(\"$t\"" "$H" || { echo "falta $t"; return 1; }
    done
}

# ------------------------------------------------------------ Modos, Perfiles, Menú Inicio, Novedades, widgets

@test "Modos: tres de fábrica, deshacen al apagar y están en el centro de control y en Personalizar" {
    m=$Q/services/Modes.qml
    for id in relax focus night; do grep -q "id: \"$id\"" "$m" || { echo "falta $id"; return 1; }; done
    grep -q 'Settings.setUi("modeBefore", before)' "$m"
    grep -q 'function restorePatch' "$m"
    grep -q 'case "mode": Modes.quickToggle(); break;' "$Q/modules/controlcenter/ControlCenter.qml"
    # setMany solo escribe claves que existen: los ajustes nuevos tienen que estar declarados
    for k in activeMode lastMode modeBefore customModes profile lastVersion hiddenApps; do
        grep -qE "property (string|var) $k:" "$Q/services/Settings.qml" || { echo "falta ui.$k"; return 1; }
    done
    grep -q 'property var desktopWidgets: \[\]' "$Q/services/Settings.qml"
    grep -q 'property string launcher: "center"' "$Q/services/Settings.qml"
}

@test "Personalizar trae Perfil, Menú Inicio, Modos y Pasar desde Windows" {
    f=$P/Personalize.qml
    for id in profile launcher modes migrate; do
        grep -q "{ id: \"$id\"" "$f" || { echo "falta la página $id"; return 1; }
    done
    for c in ProfilePage ModesPage LauncherPage MigratePage; do
        [ -f "$P/$c.qml" ] || { echo "falta $c.qml"; return 1; }
        grep -q "$c {}" "$f" || { echo "$c no se carga"; return 1; }
    done
}

@test "Perfiles: tres, en la bienvenida, y las apps nunca se instalan en la sesión en vivo" {
    f=$Q/services/Profiles.qml
    for id in work gaming full; do grep -q "id: \"$id\"" "$f" || { echo "falta $id"; return 1; }; done
    grep -q 'if (withApps && !Shell.live) Quickshell.execDetached(\["ranitax-perfil", "apps", id\])' "$f"
    grep -q 'win.pickProfile(modelData.id)' "$Q/modules/welcome/Welcome.qml"
    grep -q 'Settings.setUi("lastVersion", Shell.novedades)' "$Q/modules/welcome/Welcome.qml"
}

@test "ranitax-perfil: valida el perfil, no instala en vivo e instala solo lo que falta" {
    run bash $I/bin/ranitax-perfil apps otro
    [ "$status" -eq 2 ]
    stub pacman 'echo "pacman $*" >> "$LOG"; [[ $1 == -Qq && $2 == mangohud ]]'
    stub kitty 'echo "kitty $*" >> "$LOG"'
    stub notify-send 'echo "notify $*" >> "$LOG"'
    mkdir -p "$BATS_TEST_TMPDIR/vivo/run/archiso"
    RANITAX_ROOT=$BATS_TEST_TMPDIR/vivo run bash $I/bin/ranitax-perfil apps gaming
    [ "$status" -eq 0 ]
    [ ! -e "$LOG" ]
    run bash $I/bin/ranitax-perfil apps gaming
    [ "$status" -eq 0 ]
    grep -q '^kitty .*sudo pacman -S --needed --noconfirm gamemode lib32-gamemode lib32-mangohud' "$LOG"
    ! grep -q 'noconfirm.* mangohud ' "$LOG" || false
    rm -f "$LOG"
    run bash $I/bin/ranitax-perfil apps full
    [ "$status" -eq 0 ]
    ! grep -q '^kitty' "$LOG" 2>/dev/null || false
}

@test "Menú Inicio: tres estilos, apps quitadas del menú y vuelta atrás" {
    grep -q 'const s = win.clipMode ? "center" : (Settings.layout.launcher || "center");' "$Q/modules/launcher/Launcher.qml"
    grep -q '"Quitar del menú"' "$Q/modules/launcher/Launcher.qml"
    grep -q 'readonly property var menu: all.filter(a => hidden.indexOf(a.id) < 0' "$Q/services/Apps.qml"
    grep -q 'function unhideAll' "$Q/services/Apps.qml"
    for v in center corner full; do grep -q "{ v: \"$v\"" "$P/LauncherPage.qml" || { echo "falta $v"; return 1; }; done
    python3 -c 'import json,sys; assert json.load(open(sys.argv[1]))["layout"]["launcher"] == "center"' $I/tema/settings.json
}

@test "Novedades: una vez tras actualizar, nunca en vivo ni en una instalación nueva" {
    grep -q 'readonly property string novedades: "' "$Q/services/Shell.qml"
    grep -q 'Settings.ui.welcomed && !Shell.live' "$Q/shell.qml"
    grep -q '(Settings.ui.lastVersion ?? "") !== Shell.novedades' "$Q/shell.qml"
    grep -q 'Settings.setUi("lastVersion", Shell.novedades)' "$Q/modules/whatsnew/WhatsNew.qml"
    grep -q 'Theme.mark' "$Q/modules/whatsnew/WhatsNew.qml"
}

@test "widgets del escritorio: reloj, clima, notas y uso del PC, sin cambiar el estilo" {
    for t in clock weather notes sysmon; do
        grep -q "type: \"$t\"" "$Q/modules/desktop/DesktopIcons.qml" || { echo "falta $t"; return 1; }
    done
    grep -q 'DesktopWidget {' "$Q/modules/desktop/DesktopIcons.qml"
    grep -q 'WlrKeyboardFocus.OnDemand' "$Q/modules/desktop/DesktopIcons.qml"
    grep -q 'key !== "desktopWidgets"' "$Q/services/Settings.qml"
    grep -q 'title: "Widgets"' "$P/DesktopPage.qml"
}

@test "las piezas nuevas usan Txt, Theme y nada de hex, Shapes ni emojis" {
    for f in $Q/modules/{BatteryWatch,OutputsWatch}.qml $Q/modules/whatsnew/WhatsNew.qml $Q/modules/desktop/DesktopWidget.qml \
             $P/{ModesPage,ProfilePage,LauncherPage,MigratePage}.qml $Q/services/{KbdLight,Modes,Profiles}.qml; do
        ! grep -nE '#[0-9A-Fa-f]{3,8}\b' "$f" || { echo "hex en $f"; return 1; }
        ! grep -nE '^\s*Text \{|QtQuick.Shapes' "$f" || { echo "Text o Shapes en $f"; return 1; }
        ! grep -nP '[\x{1F300}-\x{1FAFF}\x{2600}-\x{27BF}]' "$f" || { echo "emoji en $f"; return 1; }
    done
}

# ------------------------------------------------------------ Pasar desde Windows

crear_windows() {
    W=$BATS_TEST_TMPDIR/win
    mkdir -p "$W/Users/Ana/Documents/Tareas" "$W/Users/Ana/Pictures" "$W/Users/Public/Documents" "$W/Users/Default" \
             "$W/Users/Ana/AppData/Local/Google/Chrome/User Data/Default"
    echo "hola" > "$W/Users/Ana/Documents/Tareas/informe.txt"
    echo "nuevo" > "$W/Users/Ana/Documents/notas.txt"
    echo "foto" > "$W/Users/Ana/Pictures/playa.jpg"
    echo "[.ShellClassInfo]" > "$W/Users/Ana/Documents/desktop.ini"
    cat > "$W/Users/Ana/AppData/Local/Google/Chrome/User Data/Default/Bookmarks" <<'J'
{"roots": {"bookmark_bar": {"type": "folder", "name": "Barra", "children": [
  {"type": "url", "name": "Ranitas <3", "url": "https://example.org/?a=1&b=2"},
  {"type": "url", "name": "Malo", "url": "javascript:alert(1)"}]}, "other": {"type": "folder", "children": []}}}
J
    stub xdg-user-dir 'case $1 in DOCUMENTS) echo "$HOME/Documentos";; PICTURES) echo "$HOME/Imágenes";; *) echo "$HOME";; esac'
}

@test "ranitax-migrar buscar: cuentas (sin Public ni Default), carpetas con tamaño y favoritos" {
    crear_windows
    run python3 $I/bin/ranitax-migrar buscar --raiz "$W"
    [ "$status" -eq 0 ]
    echo "$output"
    [ "$(grep -c '^cuenta' <<<"$output")" -eq 1 ]
    grep -qP "^cuenta\t$W/Users/Ana\tAna\t$" <<<"$output"
    grep -qP "^carpeta\t$W/Users/Ana/Documents\tdocumentos\t11$" <<<"$output"
    grep -qP "^carpeta\t$W/Users/Ana/Pictures\timagenes\t5$" <<<"$output"
    grep -qP "^favoritos\t.*/Bookmarks\tchrome\t2$" <<<"$output"
}

@test "ranitax-migrar copiar: a «De Windows», sin pisar nada y con los favoritos en HTML seguro" {
    crear_windows
    mkdir -p "$HOME/Documentos/De Windows"
    echo "mío" > "$HOME/Documentos/De Windows/notas.txt"
    run python3 $I/bin/ranitax-migrar copiar "$W/Users/Ana" documentos imagenes favoritos
    [ "$status" -eq 0 ]
    echo "$output"
    [ "$(cat "$HOME/Documentos/De Windows/Tareas/informe.txt")" = hola ]
    [ "$(cat "$HOME/Documentos/De Windows/notas.txt")" = "mío" ]
    [ "$(cat "$HOME/Imágenes/De Windows/playa.jpg")" = foto ]
    [ ! -e "$HOME/Documentos/De Windows/desktop.ini" ]
    h="$HOME/Documentos/De Windows/Favoritos de Google Chrome.html"
    grep -qF '<A HREF="https://example.org/?a=1&amp;b=2">Ranitas &lt;3</A>' "$h"
    ! grep -q 'javascript' "$h" || false
    grep -qP '^fin\tok\t2 archivos copiados, 1 ya estaban, 1 listas de favoritos\.$' <<<"$output"
    ! ls -R "$HOME" | grep -q 'ranitax-parcial' || false
}

@test "ranitax-migrar: claves desconocidas y carpetas que no existen no copian nada" {
    crear_windows
    run python3 $I/bin/ranitax-migrar copiar "$W/Users/Ana" ../etc
    [ "$status" -eq 2 ]
    run python3 $I/bin/ranitax-migrar copiar "$W/Users/Nadie" documentos
    [ "$status" -eq 1 ]
    grep -qP '^fin\terror\t' <<<"$output"
    [ ! -e "$HOME/Documentos" ]
}

# ------------------------------------------------------------ instalador: «Tus apps»

@test "Calamares: «Tus apps» va antes del resumen y el job ranitaxapps antes del cargador de arranque" {
    run python3 -c 'import yaml
s = yaml.safe_load(open("'"$C"'/settings.conf"))
show = [x for p in s["sequence"] for k, v in p.items() if k == "show" for x in v]
ex = [x for p in s["sequence"] for k, v in p.items() if k == "exec" for x in v]
assert show.index("notesqml@apps") == show.index("summary") - 1, show
assert ex.index("users") < ex.index("ranitaxapps") < ex.index("bootloader"), ex
assert {"id": "apps", "module": "notesqml", "config": "notesqml-apps.conf"} in s["instances"]
print("ok")'
    echo "$output"
    [ "$output" = ok ]
    [ "$(python3 -c 'import yaml,sys; print(yaml.safe_load(open(sys.argv[1]))["qmlFilename"])' "$C/modules/notesqml-apps.conf")" = tus-apps ]
    python3 -c 'import yaml,sys; d = yaml.safe_load(open(sys.argv[1])); assert d["interface"] == "python" and d["name"] == "ranitaxapps"' "$J/module.desc"
    python3 -m py_compile "$J/main.py"
}

@test "«Tus apps»: paleta de RanitaxOS, las mismas claves que lee el job y nunca detiene la instalación" {
    q=$C/branding/ranitax/tus-apps.qml
    run python3 tests/config/palette-check.py --css "$q"
    [ "$status" -eq 0 ]
    for k in ranitaxApps ranitaxAppNames ranitaxAppsWhen; do
        grep -q "Global.insert(\"$k\"" "$q" || { echo "QML no guarda $k"; return 1; }
        grep -q "gs.value(\"$k\")" "$J/main.py" || { echo "el job no lee $k"; return 1; }
    done
    ! grep -qE 'import QtQuick\.(Shapes|Effects)' "$q" || false
    grep -q 'except Exception as e:  # nunca romper la instalación por una app' "$J/main.py"
    ! grep -q 'return ("' "$J/main.py" || false     # un job de Calamares que devuelve una tupla detiene la instalación
}

@test "ranitax-apps-pendientes: instala con ribbit, deja solo lo que falló y avisa" {
    stub nmcli 'echo full'
    stub notify-send 'echo "notify $*" >> "$LOG"'
    stub qs 'echo "qs $*" >> "$LOG"'
    stub ribbit 'echo "ribbit $*" >> "$LOG"; [[ $4 != com.spotify.Client ]]'
    run bash $I/bin/ranitax-apps-pendientes
    [ "$status" -eq 0 ]
    [ ! -e "$LOG" ]
    mkdir -p "$XDG_STATE_HOME/ranitax"
    printf 'com.discordapp.Discord\tDiscord\ncom.spotify.Client\tSpotify\n../../x\tMalo\n' > "$XDG_STATE_HOME/ranitax/apps-pendientes"
    RANITAX_ESPERA=0 run bash $I/bin/ranitax-apps-pendientes
    [ "$status" -eq 0 ]
    grep -qx 'ribbit tienda instalar flatpak com.discordapp.Discord' "$LOG"
    grep -qx 'ribbit tienda instalar flatpak com.spotify.Client' "$LOG"
    ! grep -q 'Malo\|\.\./' "$LOG" || false
    [ "$(cat "$XDG_STATE_HOME/ranitax/apps-pendientes")" = "$(printf 'com.spotify.Client\tSpotify')" ]
    grep -q 'notify .*Algunas apps no se pudieron instalar' "$LOG"
    grep -qx 'qs -c ranitax ipc call apps reload' "$LOG"
}

@test "el paquete instala los programas nuevos, el autoarranque y el acceso de Pasar desde Windows" {
    for b in ranitax-monitores ranitax-perfil ranitax-apps-pendientes ranitax-migrar; do
        [ -x "$I/bin/$b" ] || { echo "$b no es ejecutable"; return 1; }
        grep -q "install -Dm755 bin/$b \"\$pkgdir/usr/bin/$b\"" $I/PKGBUILD || { echo "PKGBUILD no instala $b"; return 1; }
    done
    grep -q 'etc/xdg/autostart/ranitax-apps-pendientes.desktop' $I/PKGBUILD
    grep -q '^Exec=qs -c ranitax ipc call shell personalizePage migrate$' "$Q/assets/ranitax-migrar.desktop"
    grep -q "'udisks2'" $I/PKGBUILD
    [ -s "$I/CREDITOS.md" ]
}

@test "ajustes: los nombres viejos «quantum» (estilo y sonidos) se traducen a «noche» y «ranitax» al cargar" {
    f=$Q/services/Settings.qml
    grep -q 'adapter.ui.style === "quantum") { adapter.ui.style = "noche"' "$f"
    grep -q 'adapter.sounds.pack === "quantum") { adapter.sounds.pack = "ranitax"' "$f"
    [ -f "$Q/styles/1-noche.json" ]
}

@test "dpi: ranitax-mouse lista los mouse de ratbagctl con su DPI y cambia el DPI (sin Piper ni Solaar)" {
    b="$BATS_TEST_TMPDIR/bin"; mkdir -p "$b"
    cat > "$b/ratbagctl" <<'R'
#!/bin/sh
echo "$*" >> "$BATS_TEST_TMPDIR/ratbag.log"
case "$*" in
    list) printf 'hollering-marmot:       Logitech G403 HERO\n' ;;
    "hollering-marmot dpi get") echo "1600dpi" ;;
    "hollering-marmot dpi get-all") echo "400 800 1600 3200 6400" ;;
esac
R
    chmod +x "$b/ratbagctl"
    PATH="$b:$PATH" run bash $I/bin/ranitax-mouse info
    [ "$status" -eq 0 ]
    [ "$output" = "$(printf 'mouse\thollering-marmot\tLogitech G403 HERO\t1600\t400,800,1600,3200,6400')" ]
    PATH="$b:$PATH" run bash $I/bin/ranitax-mouse dpi hollering-marmot 3200
    [ "$status" -eq 0 ]
    grep -qx 'hollering-marmot dpi set 3200' "$BATS_TEST_TMPDIR/ratbag.log"
    PATH="$b:$PATH" run bash $I/bin/ranitax-mouse dpi hollering-marmot "1; rm -rf ~"
    [ "$status" -eq 2 ]
    grep -q "'libratbag'" $I/PKGBUILD
    grep -q 'install -Dm755 bin/ranitax-mouse' $I/PKGBUILD
    grep -q '"ranitax-mouse", "info"' $P/InputPage.qml
    grep -q 'Settings.set("mouse", "sideButtons", v)' $P/InputPage.qml
}
