#!/usr/bin/env bats
# RanitaxOS v1.1 — Fase B: Modo consola (biblioteca de juegos y mando).
# Ejecutar dentro de WSL como builder, desde la raíz del repo:  bats tests/interfaz/

setup() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    Q=pkgs/ranitax-interfaz/files/ranitax
    J=pkgs/ranitax-interfaz/bin/ranitax-juegos
    M=pkgs/ranitax-interfaz/bin/ranitax-mando
    H="$BATS_TEST_TMPDIR/home"
    mkdir -p "$H"
}

# Biblioteca de ejemplo: dos bibliotecas de Steam (una con Proton, que no es juego), Lutris, Heroic y .desktop
fixtures() {
    local s="$H/.local/share/Steam"
    mkdir -p "$s/steamapps" "$H/juegos2/steamapps" "$s/appcache/librarycache/620"
    printf '"libraryfolders"\n{\n\t"0"\n\t{\n\t\t"path"\t\t"%s"\n\t}\n\t"1"\n\t{\n\t\t"path"\t\t"%s"\n\t}\n}\n' "$s" "$H/juegos2" \
        > "$s/steamapps/libraryfolders.vdf"
    printf '"AppState"\n{\n\t"appid"\t\t"620"\n\t"name"\t\t"Portal 2"\n\t"StateFlags"\t\t"4"\n}\n' > "$s/steamapps/appmanifest_620.acf"
    printf '"AppState"\n{\n\t"appid"\t\t"1493710"\n\t"name"\t\t"Proton Experimental"\n\t"StateFlags"\t\t"4"\n}\n' > "$s/steamapps/appmanifest_1493710.acf"
    printf '"AppState"\n{\n\t"appid"\t\t"413150"\n\t"name"\t\t"Stardew Valley"\n\t"StateFlags"\t\t"6"\n}\n' > "$H/juegos2/steamapps/appmanifest_413150.acf"
    # a medio descargar (sin el bit 4): no sale
    printf '"AppState"\n{\n\t"appid"\t\t"730"\n\t"name"\t\t"Counter-Strike 2"\n\t"StateFlags"\t\t"1026"\n}\n' > "$H/juegos2/steamapps/appmanifest_730.acf"
    : > "$s/appcache/librarycache/620/library_600x900.jpg"

    mkdir -p "$H/.local/share/lutris"
    python3 - "$H/.local/share/lutris/pga.db" <<'PY'
import sqlite3, sys
c = sqlite3.connect(sys.argv[1])
c.execute("CREATE TABLE games (id INTEGER, name TEXT, slug TEXT, runner TEXT, installed INTEGER)")
c.executemany("INSERT INTO games VALUES (?,?,?,?,?)", [
    (7, "Celeste", "celeste", "linux", 1),
    (8, "Portal 2", "portal-2", "steam", 1),
    (9, "No instalado", "x", "wine", 0)])
c.commit()
PY
    mkdir -p "$H/.config/heroic/legendaryConfig/legendary" "$H/.config/heroic/gog_store"
    echo '{"Fortnite": {"title": "Fortnite"}}' > "$H/.config/heroic/legendaryConfig/legendary/installed.json"
    echo '{"installed": [{"appName": "1207658924"}]}' > "$H/.config/heroic/gog_store/installed.json"

    local a="$H/.local/share/applications"
    mkdir -p "$a"
    printf '[Desktop Entry]\nType=Application\nName=SuperTux\nExec=supertux2 %%f\nIcon=supertux\nCategories=Game;ArcadeGame;\n' > "$a/supertux.desktop"
    printf '[Desktop Entry]\nType=Application\nName=Editor\nExec=editor\nCategories=Utility;\n' > "$a/editor.desktop"
    printf '[Desktop Entry]\nType=Application\nName=Portal 2\nExec=steam steam://rungameid/620\nCategories=Game;\n' > "$a/steam_app_620.desktop"
    printf '[Desktop Entry]\nType=Application\nName=Steam\nExec=steam %%U\nIcon=steam\nCategories=Game;\n' > "$a/steam.desktop"
    printf '[Desktop Entry]\nType=Application\nName=Oculto\nExec=x\nNoDisplay=true\nCategories=Game;\n' > "$a/oculto.desktop"
}

lista() {
    HOME="$H" XDG_DATA_HOME= XDG_CONFIG_HOME= XDG_CACHE_HOME= XDG_DATA_DIRS="$BATS_TEST_TMPDIR/vacio" python3 "$J" lista
}

@test "juegos: Steam lee todas las bibliotecas, solo lo instalado y sin Proton ni runtimes" {
    fixtures
    run lista
    echo "$output"
    [ "$status" -eq 0 ]
    [[ $output == *$'steam:620\tsteam\tPortal 2\t'*library_600x900.jpg$'\t620'* ]]
    [[ $output == *$'steam:413150\tsteam\tStardew Valley'* ]]
    [[ $output != *"Proton"* ]]
    [[ $output != *"Counter-Strike"* ]]
}

@test "juegos: Lutris (sin los de Steam ni los no instalados), Heroic y nativos" {
    fixtures
    run lista
    [[ $output == *$'lutris:7\tlutris\tCeleste'* ]]
    [[ $output != *"No instalado"* ]]
    [ "$(echo "$output" | grep -c 'Portal 2')" -eq 1 ]
    [[ $output == *$'heroic:legendary/Fortnite\theroic\tFortnite'* ]]
    [[ $output == *$'heroic:gog/1207658924'* ]]
    [[ $output == *$'nativo\tSuperTux\ticon:supertux'* ]]
    [[ $output != *"Editor"* ]]
    [[ $output != *"Oculto"* ]]
    # Steam mismo va como lanzador, al final
    [[ "$(echo "$output" | tail -1)" == *$'lanzador\tSteam'* ]]
}

@test "juegos: cada línea tiene 5 columnas (contrato del TSV de la consola)" {
    fixtures
    run lista
    while IFS= read -r l; do
        [ "$(printf '%s' "$l" | awk -F'\t' '{print NF}')" -eq 5 ]
    done <<< "$output"
}

@test "juegos: sin ninguna biblioteca devuelve vacío y sale 0" {
    run lista
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "juegos: lanzar rechaza referencias raras (no ejecuta nada)" {
    run python3 "$J" lanzar steam '620; rm -rf /'
    [ "$status" -eq 2 ]
    run python3 "$J" lanzar heroic 'legendary/../../x'
    [ "$status" -eq 2 ]
    run python3 "$J" lanzar nativo /etc/passwd
    [ "$status" -eq 2 ]
    run python3 "$J" lanzar desconocido x
    [ "$status" -eq 2 ]
}

@test "juegos: no usa la red (sin sockets ni urllib)" {
    ! grep -qE 'import (socket|urllib|http|requests)' "$J" || false
}

@test "mando: botones y cruceta se traducen a acciones" {
    run python3 "$M" --simular <<'EOF'
EV_KEY BTN_SOUTH 1
EV_KEY BTN_SOUTH 0
EV_KEY BTN_EAST 1
EV_KEY BTN_MODE 1
EV_KEY BTN_TR 1
EV_ABS ABS_HAT0Y -1
EV_ABS ABS_HAT0Y 0
EV_ABS ABS_HAT0X 1
EV_ABS ABS_HAT0X 0
EOF
    [ "$status" -eq 0 ]
    [ "$output" = "$(printf 'a\nb\ninicio\nrb\narriba\nderecha')" ]
}

@test "mando: el stick usa un umbral (zona muerta) y una dirección mantenida se repite" {
    run python3 "$M" --simular <<'EOF'
EV_ABS ABS_Y 8000
EV_ABS ABS_Y 30000
ESPERAR 600
EV_ABS ABS_Y 0
ESPERAR 500
EOF
    [ "$status" -eq 0 ]
    # 8000 no supera el 50 %: nada. 30000 sí: «abajo» y, tras 400 ms, repite cada 110 ms (2 veces en los 600 ms)
    [ "$(echo "$output" | grep -c '^abajo$')" -eq 3 ]
    [ "$(echo "$output" | wc -l)" -eq 3 ]
}

@test "mando: --solo-inicio solo avisa del botón central" {
    run python3 "$M" --simular --solo-inicio <<'EOF'
EV_KEY BTN_SOUTH 1
EV_KEY BTN_MODE 1
EV_ABS ABS_HAT0Y 1
EOF
    [ "$output" = "inicio" ]
}

@test "paquete: instala ranitax-juegos y ranitax-mando, y depende de python-evdev" {
    p=pkgs/ranitax-interfaz/PKGBUILD
    grep -q 'install -Dm755 bin/ranitax-juegos "$pkgdir/usr/bin/ranitax-juegos"' "$p"
    grep -q 'install -Dm755 bin/ranitax-mando "$pkgdir/usr/bin/ranitax-mando"' "$p"
    grep -q "'python-evdev'" "$p"
    [ -x pkgs/ranitax-interfaz/bin/ranitax-juegos ] || git ls-files -s pkgs/ranitax-interfaz/bin/ranitax-juegos | grep -q '^100755'
}

@test "consola: apagada no cuesta nada (Loader inactivo y sin proceso del mando)" {
    c=$Q/modules/console/ConsoleMode.qml
    g=$Q/services/Games.qml
    grep -q 'active: Shell.consoleOpen' "$c"
    grep -q 'running: Settings.gaming.consoleMode' "$g"
    grep -q 'property bool consoleMode: false' "$Q/services/Settings.qml"
}

@test "consola: al salir devuelve el Modo Juego a como estaba antes de entrar" {
    s=$Q/services/Shell.qml
    grep -q '_gameBeforeConsole = gameMode' "$s"
    grep -q 'if (!_gameBeforeConsole) setGameMode(false)' "$s"
}

@test "consola: sin emojis ni colores sueltos" {
    ! grep -nE '#[0-9a-fA-F]{3,8}\b' $Q/modules/console/*.qml $Q/services/Games.qml || false
    ! grep -nP '[\x{1F300}-\x{1FAFF}\x{2600}-\x{27BF}]' $Q/modules/console/*.qml $Q/services/Games.qml || false
}

@test "consola: abierta por IPC, la capa y la página Juegos cargan sin errores de QML (carga real)" {
    command -v qs >/dev/null || skip "quickshell no instalado: la carga real corre donde esté qs"
    [ -n "${WAYLAND_DISPLAY:-}" ] || skip "sin sesión Wayland (WSLg la trae)"
    CARGAR_AJUSTES='{"ui":{"welcomed":true},"gaming":{"consoleMode":true}}' \
        CARGAR_IPC='shell consoleMode;shell personalizePage games' \
        run bash tests/interfaz/cargar-interfaz.sh 60
    echo "$output"
    [ "$status" -eq 0 ]
}
