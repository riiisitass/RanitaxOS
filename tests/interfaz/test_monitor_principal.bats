#!/usr/bin/env bats
# ranitax-monitor-principal: regla de escritorio 1 en el monitor elegido (hyprctl y xrandr falsos).

setup() {
    MP="python3 $BATS_TEST_DIRNAME/../../pkgs/ranitax-interfaz/bin/ranitax-monitor-principal"
    export HOME="$BATS_TEST_TMPDIR/home" XDG_CONFIG_HOME="$BATS_TEST_TMPDIR/home/.config" LOG="$BATS_TEST_TMPDIR/calls.log"
    mkdir -p "$BATS_TEST_TMPDIR/bin" "$XDG_CONFIG_HOME/ranitax"
    export PATH="$BATS_TEST_TMPDIR/bin:$PATH"
    cat > "$BATS_TEST_TMPDIR/bin/hyprctl" <<'H'
#!/usr/bin/env bash
echo "hyprctl $*" >> "$LOG"
[[ $* == "monitors -j" ]] && echo '[{"name":"eDP-1"},{"name":"HDMI-A-1"}]'
exit 0
H
    printf '#!/usr/bin/env bash\necho "xrandr $*" >> "$LOG"\n' > "$BATS_TEST_TMPDIR/bin/xrandr"
    chmod +x "$BATS_TEST_TMPDIR/bin/hyprctl" "$BATS_TEST_TMPDIR/bin/xrandr"
}

@test "con nombre: escritorio 1 por defecto en ese monitor y principal en XWayland" {
    run $MP HDMI-A-1
    [ "$status" -eq 0 ]
    grep -qF 'hl.workspace_rule({ workspace = "1", monitor = "HDMI-A-1", default = true })' "$LOG"
    grep -qx 'xrandr --output HDMI-A-1 --primary' "$LOG"
}

@test "sin nombre lee display.primary de settings.json" {
    echo '{"display": {"primary": "eDP-1"}}' > "$XDG_CONFIG_HOME/ranitax/settings.json"
    run $MP
    [ "$status" -eq 0 ]
    grep -qF 'monitor = "eDP-1"' "$LOG"
}

@test "sin nombre ni ajuste no hace nada" {
    run $MP
    [ "$status" -eq 0 ]
    [ ! -f "$LOG" ]
}

@test "monitor desconectado sale 1 sin crear la regla" {
    run $MP DP-9
    [ "$status" -eq 1 ]
    ! grep -q 'eval' "$LOG" || false
}

@test "nombre con caracteres raros se rechaza antes de llamar a Hyprland" {
    run $MP 'x"}) os.execute("rm'
    [ "$status" -eq 2 ]
    [ ! -f "$LOG" ]
}
