#!/usr/bin/env bats
# ranitax-tema: configurador de apariencia para Hyprland. Se prueba en un HOME temporal (sin recargar nada).

setup() {
    T="$BATS_TEST_DIRNAME/../../pkgs/ranitax-interfaz/tema"
    export HOME="$BATS_TEST_TMPDIR/home" RANITAX_DEV=1 RANITAX_SHARE="$T" RANITAX_SYSTEM_SETTINGS="$T/settings.json"
    export XDG_CONFIG_HOME="$HOME/.config" XDG_STATE_HOME="$HOME/.local/state" XDG_DATA_HOME="$HOME/.local/share"
    export XDG_DATA_DIRS="$BATS_TEST_TMPDIR/share"
    mkdir -p "$HOME" "$BATS_TEST_TMPDIR/bin" "$BATS_TEST_TMPDIR/share/icons/WhiteSur-green-dark" "$BATS_TEST_TMPDIR/share/icons/WhiteSur-dark"
    touch "$BATS_TEST_TMPDIR/share/icons/WhiteSur-green-dark/index.theme" "$BATS_TEST_TMPDIR/share/icons/WhiteSur-dark/index.theme"
    # Sin máquina virtual (en WSL systemd-detect-virt diría que sí y apagaría el desenfoque) ni matugen
    printf '#!/bin/sh\nexit 1\n' > "$BATS_TEST_TMPDIR/bin/systemd-detect-virt"
    chmod +x "$BATS_TEST_TMPDIR/bin/systemd-detect-virt"
    export PATH="$BATS_TEST_TMPDIR/bin:$PATH"
    TEMA="python3 $T/ranitax-tema"
    S="$XDG_STATE_HOME/ranitax"
}

@test "de fábrica (estilo Ranitax): paleta fija de la rana, íconos WhiteSur verdes y esquinas redondas" {
    run $TEMA apply
    [ "$status" -eq 0 ]
    grep -q '"primary": "#84b98e"' "$S/colors.json"
    grep -q '"surface": "#1a1b26"' "$S/colors.json"
    [ "$(cat "$S/icon-theme")" = "WhiteSur-green-dark" ]
    grep -q 'rounding = 14,' "$S/hyprland-tema.lua"
    grep -q 'active_border = "rgba(ffffff1a)"' "$S/hyprland-tema.lua"   # Liquid Glass: sin borde de color
    grep -q 'blur = { enabled = true' "$S/hyprland-tema.lua"
    grep -q 'tema-vidrio' "$S/hyprland-tema.lua"
    ! grep -q 'tema-flotantes' "$S/hyprland-tema.lua"
    grep -q 'Generado por ranitax-tema' "$XDG_CONFIG_HOME/kitty/ranitax-tema.conf"
    grep -q '@define-color accent_color #84b98e;' "$XDG_CONFIG_HOME/gtk-4.0/gtk.css"
    grep -q 'icon_theme=WhiteSur-green-dark' "$XDG_CONFIG_HOME/qt6ct/qt6ct.conf"
}

@test "otro estilo con acento propio (Clásico, azul): la paleta se calcula y los íconos siguen siendo los de RanitaxOS" {
    run $TEMA set ui.style clasico
    run $TEMA set appearance.accent '#2F7BFF'
    run $TEMA set windows.corners sharp
    [ "$status" -eq 0 ]
    ! grep -q '"primary": "#84b98e"' "$S/colors.json"
    [ "$(cat "$S/icon-theme")" = "WhiteSur-green-dark" ]
    grep -q 'rounding = 0,' "$S/hyprland-tema.lua"
}

@test "modo juego: sin animaciones ni desenfoque; al salir vuelven" {
    run $TEMA gamemode on
    [ "$status" -eq 0 ]
    grep -q 'animations = { enabled = false }' "$S/hyprland-tema.lua"
    grep -q 'blur = { enabled = false' "$S/hyprland-tema.lua"
    ! grep -q 'hl.animation' "$S/hyprland-tema.lua"
    run $TEMA gamemode off
    grep -q 'animations = { enabled = true }' "$S/hyprland-tema.lua"
}

@test "ventanas flotantes y mouse: se escriben en el Lua de Hyprland" {
    run $TEMA set windows.tiling false
    run $TEMA set mouse.natural true
    [ "$status" -eq 0 ]
    grep -q 'tema-flotantes' "$S/hyprland-tema.lua"
    grep -q '        natural_scroll = true,' "$S/hyprland-tema.lua"
}

@test "no pisa un archivo editado a mano" {
    mkdir -p "$XDG_CONFIG_HOME/gtk-3.0"
    echo "mi css" > "$XDG_CONFIG_HOME/gtk-3.0/gtk.css"
    run $TEMA apply
    [ "$(cat "$XDG_CONFIG_HOME/gtk-3.0/gtk.css")" = "mi css" ]
}

@test "decoración de fábrica: sombra suave, separación 10, borde degradado quieto, escritorios deslizando, sin atenuar" {
    run $TEMA apply
    [ "$status" -eq 0 ]
    f="$S/hyprland-tema.lua"
    grep -qF '        gaps_in = 5,' "$f"
    grep -qF '        gaps_out = 10,' "$f"
    grep -qF '        shadow = { enabled = true, range = 14, render_power = 3, color = "rgba(00000066)" },' "$f"
    grep -qF '        dim_inactive = false,' "$f"
    grep -qF 'leaf = "workspaces"' "$f"
    grep -q 'leaf = "workspaces".*style = "slide"' "$f"
    ! grep -q 'borderangle' "$f"
}

@test "decoración elegida: sin sombra, pegadas, borde animado, escritorios con fundido y atenuar inactivas" {
    $TEMA set windows.shadows none
    $TEMA set windows.gaps 0
    $TEMA set windows.border animated
    $TEMA set windows.workspaceAnimation fade
    run $TEMA set windows.dimInactive 0.2
    [ "$status" -eq 0 ]
    f="$S/hyprland-tema.lua"
    grep -qF '        gaps_in = 0,' "$f"
    grep -qF '        gaps_out = 0,' "$f"
    grep -qF '        shadow = { enabled = false },' "$f"
    grep -qF '        dim_inactive = true,' "$f"
    grep -qF '        dim_strength = 0.20,' "$f"
    grep -q 'leaf = "workspaces".*style = "fade"' "$f"
    grep -q 'leaf = "borderangle".*style = "loop"' "$f"
}

@test "decoración: valores raros se corrigen (separación negativa o enorme, estilo desconocido)" {
    $TEMA set windows.gaps 999
    $TEMA set windows.shadows enorme
    run $TEMA set windows.dimInactive 7
    [ "$status" -eq 0 ]
    f="$S/hyprland-tema.lua"
    grep -qF '        gaps_out = 30,' "$f"
    grep -qF 'range = 14' "$f"
    grep -qF '        dim_strength = 0.50,' "$f"
}

@test "borde de color sólido: solo el acento, sin degradado" {
    run $TEMA set windows.border accent
    f="$S/hyprland-tema.lua"
    grep -q '^            active_border = "rgba(' "$f"
}

@test "Liquid Glass de fábrica: borde de vidrio casi invisible y desenfoque con vibrancia" {
    run $TEMA apply
    f="$S/hyprland-tema.lua"
    grep -qF '            active_border = "rgba(ffffff1a)",' "$f"
    grep -qF '            inactive_border = "rgba(ffffff0d)",' "$f"
    grep -qF 'blur = { enabled = true, size = 8, passes = 3, vibrancy = 0.20, noise = 0.01 },' "$f"
}

@test "kitty translúcido, barra de desplazamiento fina y ventanas flotantes con tamaño cómodo" {
    cd "$BATS_TEST_DIRNAME/../.."
    k=pkgs/ranitax-desktop/root/etc/skel/.config/kitty/kitty.conf
    h=pkgs/ranitax-desktop/root/etc/skel/.config/hypr/hyprland.lua
    grep -qx 'background_opacity 0.78' "$k"
    grep -qx 'background_blur 1' "$k"
    grep -qx 'scrollbar_width 0.25' "$k"
    grep -qx 'remember_window_size no' "$k"
    grep -qx 'scrollbar_handle_opacity 0.35' "$k"
    # solo tamaño (sin forzar flotante): se usa cuando la ventana flota
    grep -qF 'hl.window_rule({ name = "terminal-tamano", match = { class = "^(kitty)$" }, size = "900 560", center = true })' "$h"
    grep -qF 'hl.window_rule({ name = "archivos-tamano", match = { class = "^(thunar)$" }, size = "1100 700", center = true })' "$h"
}

@test "barras de título de fábrica: plugin solo si coincide la versión, botones macOS a la derecha" {
    run $TEMA apply
    f="$S/hyprland-tema.lua"
    grep -qF 'local v = f and f:read("l")' "$f"
    # se pide en cada recarga: si falta en una, Hyprland lo descarga y vuelve a recargar (bucle que lo tumba)
    grep -qF 'if v == hl.version() then pcall(hl.plugin.load, "/usr/lib/hyprland-plugins/hyprbars.so") end' "$f"
    ! grep -q 'not hl.plugin.hyprbars' "$f"
    grep -qF 'enabled = true, bar_height = 34,' "$f"
    grep -qF 'bar_buttons_alignment = "right", icon_on_hover = true,' "$f"
    # a la derecha el primero que se agrega queda en el extremo: cerrar, maximizar, minimizar
    [ "$(grep -o 'bg_color = "rgb([0-9a-f]*)"' "$f" | tr '\n' ' ')" = 'bg_color = "rgb(ff5f57)" bg_color = "rgb(28c840)" bg_color = "rgb(febc2e)" ' ]
    grep -qF 'size = 15, icon = "×"' "$f"
    grep -qF "special:minimizadas" "$f"
    # apps que ya dibujan su propia barra (libadwaita, navegadores, Steam…) no llevan otra
    grep -qF '["hyprbars:no_bar"] = true' "$f"
    grep -qF 'name = "barra-propia-no"' "$f"
}

@test "hyprbars: con el Hyprland con el que se compiló el paquete usa el del paquete" {
    printf 'hyprland 0.57.2-3
hyprgraphics 0.8.0-1
' > "$BATS_TEST_TMPDIR/build"
    RANITAX_HYPRBARS_BUILD="$BATS_TEST_TMPDIR/build" RANITAX_HYPR_STACK=$'hyprgraphics 0.8.0-1
hyprland 0.57.2-3' run $TEMA apply
    [ "$status" -eq 0 ]
    grep -qF 'if v == hl.version() then pcall(hl.plugin.load, "/usr/lib/hyprland-plugins/hyprbars.so") end' "$S/hyprland-tema.lua"
}

@test "hyprbars: Arch actualizó hyprland y ya hay uno recompilado en el equipo: carga ese" {
    printf 'hyprland 0.57.2-3
' > "$BATS_TEST_TMPDIR/build"
    key=$(printf 'hyprland 0.57.2-4' | sha256sum | cut -c1-16)
    mkdir -p "$XDG_DATA_HOME/ranitax/hyprbars/$key" && touch "$XDG_DATA_HOME/ranitax/hyprbars/$key/hyprbars.so"
    RANITAX_HYPRBARS_BUILD="$BATS_TEST_TMPDIR/build" RANITAX_HYPR_STACK='hyprland 0.57.2-4' run $TEMA apply
    [ "$status" -eq 0 ]
    grep -qF "pcall(hl.plugin.load, \"$XDG_DATA_HOME/ranitax/hyprbars/$key/hyprbars.so\")" "$S/hyprland-tema.lua"
    ! grep -q '/usr/lib/hyprland-plugins/hyprbars.so' "$S/hyprland-tema.lua" || false
}

@test "hyprbars: Arch actualizó hyprland y aún no hay uno recompilado: no carga el desfasado" {
    printf 'hyprland 0.57.2-3
' > "$BATS_TEST_TMPDIR/build"
    RANITAX_HYPRBARS_BUILD="$BATS_TEST_TMPDIR/build" RANITAX_HYPR_STACK='hyprland 0.57.2-4' run $TEMA apply
    [ "$status" -eq 0 ]
    grep -qF 'hyprbars se está recompilando para este Hyprland' "$S/hyprland-tema.lua"
    ! grep -q 'hl.plugin.load' "$S/hyprland-tema.lua" || false
    grep -qF 'if hl.plugin.hyprbars then' "$S/hyprland-tema.lua"
}

@test "barras de título elegidas: estilo mínimo, grandes, a la izquierda; y apagadas" {
    run $TEMA set windows.buttonStyle minimal
    run $TEMA set windows.buttonSize large
    run $TEMA set windows.buttonsLeft true
    f="$S/hyprland-tema.lua"
    grep -qF 'bar_buttons_alignment = "left", icon_on_hover = false,' "$f"
    grep -qF 'bg_color = "rgba(00000000)"' "$f"
    grep -qF 'size = 18, icon = "×"' "$f"
    # a la izquierda: cerrar, minimizar, maximizar (orden de macOS)
    [ "$(grep -o 'icon = "[^"]*"' "$f" | tr '\n' ' ')" = 'icon = "×" icon = "−" icon = "□" ' ]
    run $TEMA set windows.titlebars false
    grep -qF 'enabled = false, bar_height' "$f"
}

@test "el verde de la casa en otro estilo usa la paleta hecha a mano (no la calculada, que sale fosforescente)" {
    run $TEMA set ui.style custom
    run $TEMA set appearance.accent '#9ECE6A'    # el lima de antes: se toma como el verde jade nuevo
    grep -q '"primary": "#84b98e"' "$S/colors.json"
    grep -q '"primary_container": "#3f6a4b"' "$S/colors.json"
    run $TEMA set appearance.accent '#84B98E'
    grep -q '"primary": "#84b98e"' "$S/colors.json"
}

@test "guarda settings.json en el mismo archivo (la interfaz lo vigila: si se reemplaza, deja de ver los cambios)" {
    run $TEMA set dock.showClock false
    f=$XDG_CONFIG_HOME/ranitax/settings.json
    [ -f "$f" ]
    ino=$(stat -c %i "$f")
    run $TEMA set dock.showClock true
    [ "$(stat -c %i "$f")" = "$ino" ]
    python3 -c 'import json,sys; assert json.load(open(sys.argv[1]))["dock"]["showClock"] is True' "$f"
    [ ! -e "${f%.json}.tmp" ]
}

@test "animación de minimizar: el control de Personalizar llega al leaf windowsOut (antes estaba fijo)" {
    run $TEMA set windows.minimizeAnimation squeezimize
    [ "$status" -eq 0 ]
    f="$S/hyprland-tema.lua"
    grep -q 'leaf = "windowsOut".*style = "gnomed"' "$f"
    run $TEMA set windows.minimizeAnimation zoom
    grep -q 'leaf = "windowsOut".*style = "popin 80%"' "$f"
    run $TEMA set windows.minimizeAnimation none
    grep -qF 'hl.animation({ leaf = "windowsOut", enabled = false })' "$f"
}

@test "settings.json corrupto no rompe el tema: borderSize/windowOpacity con texto vuelven al de fábrica" {
    run $TEMA set windows.borderSize abc
    [ "$status" -eq 0 ]
    run $TEMA set appearance.windowOpacity nosoynumero
    [ "$status" -eq 0 ]
    # El vidrio en ventanas hace que active_opacity refleje windowOpacity; así se ve el fallback a 0.90.
    run $TEMA set appearance.glass.windows true
    [ "$status" -eq 0 ]
    f="$S/hyprland-tema.lua"
    grep -qF '        border_size = 1,' "$f"
    grep -qF '        active_opacity = 0.90,' "$f"
}

@test "settings.json con keyboard.options = null no escribe el literal «None» en el Lua" {
    mkdir -p "$XDG_CONFIG_HOME/ranitax"
    printf '{"keyboard":{"options":null,"layout":null,"variant":null}}' > "$XDG_CONFIG_HOME/ranitax/settings.json"
    run $TEMA apply
    [ "$status" -eq 0 ]
    f="$S/hyprland-tema.lua"
    grep -qF '        kb_options = "",' "$f"
    ! grep -q '"None"' "$f" || false
    ! grep -q 'kb_layout = "None"' "$f" || false
}

@test "check: valida sin aplicar (no escribe), detecta JSON inválido y claves desconocidas" {
    # De fábrica: todo bien y no escribe estado.
    run $TEMA check
    [ "$status" -eq 0 ]
    [ ! -e "$S/hyprland-tema.lua" ]
    # JSON inválido: sale 1 y lo dice.
    mkdir -p "$XDG_CONFIG_HOME/ranitax"
    printf '{roto' > "$XDG_CONFIG_HOME/ranitax/settings.json"
    run $TEMA check
    [ "$status" -eq 1 ]
    [[ $output == *"no es JSON válido"* ]]
    # Clave desconocida de nivel superior: sale 1 y la nombra.
    printf '{"aparience":{}}' > "$XDG_CONFIG_HOME/ranitax/settings.json"
    run $TEMA check
    [ "$status" -eq 1 ]
    [[ $output == *"aparience"* ]]
}

@test "botones laterales del mouse: de fábrica sin binds; volumen, música y escritorios con pcall" {
    run $TEMA apply
    [ "$status" -eq 0 ]
    ! grep -q 'mouse:27[56]' "$S/hyprland-tema.lua"
    run $TEMA set mouse.sideButtons volume
    [ "$status" -eq 0 ]
    grep -qF 'pcall(hl.bind, "mouse:275", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"))' "$S/hyprland-tema.lua"
    grep -qF 'pcall(hl.bind, "mouse:276", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"))' "$S/hyprland-tema.lua"
    run $TEMA set mouse.sideButtons media
    grep -qF 'hl.dsp.exec_cmd("playerctl next")' "$S/hyprland-tema.lua"
    run $TEMA set mouse.sideButtons workspaces
    grep -qF 'pcall(hl.bind, "mouse:276", hl.dsp.exec_cmd("ranitax-escritorio siguiente"))' "$S/hyprland-tema.lua"
    [ -x "$BATS_TEST_DIRNAME/../../pkgs/ranitax-desktop/root/usr/bin/ranitax-escritorio" ] || grep -q 'ranitax-escritorio' "$BATS_TEST_DIRNAME/../../pkgs/ranitax-desktop/root/usr/bin/ranitax-escritorio"
    run $TEMA set mouse.sideButtons native
    ! grep -q 'mouse:27[56]' "$S/hyprland-tema.lua"
}

@test "apps: forzar modo oscuro usa la variante oscura aunque el sistema esté en claro" {
    run $TEMA set appearance.mode light
    run $TEMA set appearance.forceDarkApps true
    [ "$status" -eq 0 ]
    # la bandera de GTK pide oscuro...
    grep -q 'gtk-application-prefer-dark-theme=1' "$XDG_CONFIG_HOME/gtk-4.0/settings.ini"
    # ...y los colores de las apps salen oscuros (fondo de la rana), no claros
    grep -q '@define-color window_bg_color #1a1b26;' "$XDG_CONFIG_HOME/gtk-4.0/gtk.css"
    # sin forzar, en claro, el fondo de las apps NO es el oscuro
    run $TEMA set appearance.forceDarkApps false
    ! grep -q '@define-color window_bg_color #1a1b26;' "$XDG_CONFIG_HOME/gtk-4.0/gtk.css"
}

@test "apps: apagar el tema borra nuestros archivos GTK/Qt y respeta los editados a mano" {
    run $TEMA apply
    [ -f "$XDG_CONFIG_HOME/gtk-4.0/gtk.css" ]
    # un qt6ct.conf editado a mano (sin nuestra marca) no debe borrarse
    mkdir -p "$XDG_CONFIG_HOME/qt6ct"
    echo "config mía" > "$XDG_CONFIG_HOME/qt6ct/qt6ct.conf"
    run $TEMA set appearance.themeApps false
    [ "$status" -eq 0 ]
    [ ! -f "$XDG_CONFIG_HOME/gtk-4.0/gtk.css" ]
    [ ! -f "$XDG_CONFIG_HOME/qt6ct/colors/Ranitax.conf" ]
    [ "$(cat "$XDG_CONFIG_HOME/qt6ct/qt6ct.conf")" = "config mía" ]
    # al volver a encenderlo, se regeneran
    run $TEMA set appearance.themeApps true
    [ -f "$XDG_CONFIG_HOME/gtk-4.0/gtk.css" ]
}

@test "foco: la app que pide pasar al frente pasa (enlaces de Discord) y la ventana maximizada enfocada tapa a las flotantes" {
    run $TEMA apply
    f="$S/hyprland-tema.lua"
    grep -qF 'hl.config({ misc = { focus_on_activate = true } })' "$f"
    grep -qF 'pcall(hl.on, "window.active", function(w)' "$f"
    grep -qF 'if not w or not w.fullscreen or w.fullscreen == 0 or not w.workspace then return end' "$f"
    grep -qF 'o.floating and not o.pinned and o.allowed_over_fullscreen' "$f"
    # los diálogos de la propia app (mismo pid) quedan encima: un modal detrás congelaba LibreWolf
    grep -qF 'and o.pid ~= w.pid then' "$f"
    grep -qF 'match = { modal = true }, float = true, center = true' "$f"
    grep -qF 'hl.dispatch(hl.dsp.window.alter_zorder({ mode = "bottom", window = o }))' "$f"
    # el minimizar que pide la app (reenviado por ranitax-hyprbars) sigue yendo al escritorio oculto del dock
    grep -qF 'pcall(hl.on, "window.minimize", function(w, minimizar)' "$f"
}

@test "el Lua del tema junto con hyprland.lua pasa Hyprland --verify-config" {
    command -v Hyprland >/dev/null || skip "Hyprland no instalado"
    run $TEMA apply
    [ "$status" -eq 0 ]
    mkdir -p "$XDG_CONFIG_HOME/hypr"
    cp -r "$BATS_TEST_DIRNAME/../../pkgs/ranitax-desktop/root/etc/skel/.config/hypr/." "$XDG_CONFIG_HOME/hypr/"
    run Hyprland --verify-config --config "$XDG_CONFIG_HOME/hypr/hyprland.lua"
    echo "$output"
    [ "$status" -eq 0 ]
    ! grep -qiE 'error|invalid' <<<"${output//config ok/}" || false
}
