#!/usr/bin/env bats
# ranitax-wm: manejador de ventanas e IPC para Hyprland. Se prueba con un hyprctl falso.

setup() {
    WM="$BATS_TEST_DIRNAME/../../pkgs/ranitax-interfaz/bin/ranitax-wm"
    mkdir -p "$BATS_TEST_TMPDIR/bin"
    export PATH="$BATS_TEST_TMPDIR/bin:$PATH" LOG="$BATS_TEST_TMPDIR/eval.log"
    cat > "$BATS_TEST_TMPDIR/bin/hyprctl" <<'H'
#!/usr/bin/env bash
case "$*" in
    "cursorpos -j") echo '{"x": 300, "y": 300}' ;;
    "monitors -j") echo '[{"id":0,"name":"M","x":0,"y":0,"width":1920,"height":1080,"scale":1.0,"reserved":[0,50,0,70],"activeWorkspace":{"id":1}}]' ;;
    "activewindow -j") echo '{"address":"0xb"}' ;;
    "clients -j") echo '[
      {"address":"0xa","mapped":true,"hidden":false,"at":[100,100],"size":[600,400],"workspace":{"id":1},"monitor":0,"class":"kitty","title":"zeta","focusHistoryID":1,"floating":true},
      {"address":"0xb","mapped":true,"hidden":false,"at":[200,150],"size":[600,400],"workspace":{"id":1},"monitor":0,"class":"thunar","title":"Alfa","focusHistoryID":0,"floating":false},
      {"address":"0xc","mapped":true,"hidden":false,"at":[0,0],"size":[100,100],"workspace":{"id":2},"monitor":0,"class":"steam","title":"Steam","focusHistoryID":2,"floating":true}]' ;;
    eval*) printf '%s\n' "${*#eval }" >> "$LOG"; echo ok ;;
    *) exit 1 ;;
esac
H
    chmod +x "$BATS_TEST_TMPDIR/bin/hyprctl"
}

@test "target: la ventana bajo el mouse que se usó último, con el área útil sin barra ni dock" {
    run python3 "$WM" target
    [ "$status" -eq 0 ]
    echo "$output" | python3 -c '
import json,sys; d=json.load(sys.stdin)
assert d["view"]["id"]=="0xb", d          # 0xa y 0xb están bajo el mouse; 0xb tiene foco más reciente
assert d["view"]["app-id"]=="thunar"
assert d["cursor"]=={"x":300,"y":300}
assert d["workarea"]=={"x":0,"y":50,"width":1920,"height":960}, d["workarea"]
assert d["screen"]=={"x":0,"y":0,"width":1920,"height":1080}'
}

@test "place: deja flotante, ajusta tamaño, mueve y enfoca la ventana en la zona pedida" {
    run python3 "$WM" place 0xa 0 0 0.5 1
    [ "$status" -eq 0 ]
    grep -q 'hl.dsp.window.float({ action = "enable", window = "address:0xa" })' "$LOG"
    grep -q 'hl.dsp.window.resize({ x = 948, y = 944, window = "address:0xa" })' "$LOG"
    grep -q 'hl.dsp.window.move({ x = 8, y = 58, window = "address:0xa" })' "$LOG"
    grep -q 'hl.dsp.focus({ window = "address:0xa" })' "$LOG"
}

@test "others: las demás ventanas visibles de esa pantalla, por título" {
    run python3 "$WM" others 0xa
    [ "$status" -eq 0 ]
    [ "$output" = '[{"id": "0xb", "title": "Alfa", "app-id": "thunar"}]' ]
}

@test "reach: una ventana soltada con el encabezado bajo la barra vuelve al área útil (no mientras se arrastra)" {
    export XDG_RUNTIME_DIR="$BATS_TEST_TMPDIR"
    cat > "$BATS_TEST_TMPDIR/bin/hyprctl" <<'H'
#!/usr/bin/env bash
case "$*" in
    "monitors -j") echo '[{"id":0,"x":0,"y":0,"width":1920,"height":1080,"scale":1.0,"reserved":[0,50,0,0]}]' ;;
    "clients -j") echo '[
      {"address":"0xa","mapped":true,"floating":true,"at":[300,-20],"size":[800,600],"workspace":{"name":"1"},"monitor":0,"class":"thunar"},
      {"address":"0xb","mapped":true,"floating":true,"at":[100,10],"size":[800,600],"workspace":{"name":"1"},"monitor":0,"class":"librewolf"},
      {"address":"0xc","mapped":true,"floating":true,"at":[1850,200],"size":[800,600],"workspace":{"name":"1"},"monitor":0,"class":"kitty"},
      {"address":"0xd","mapped":true,"floating":true,"at":[400,300],"size":[800,600],"workspace":{"name":"1"},"monitor":0,"class":"kitty"},
      {"address":"0xe","mapped":true,"floating":true,"at":[0,0],"size":[800,600],"workspace":{"name":"special:minimizadas"},"monitor":0,"class":"kitty"},
      {"address":"0xf","mapped":true,"floating":false,"at":[0,0],"size":[800,600],"workspace":{"name":"1"},"monitor":0,"class":"kitty"}]' ;;
    eval*) printf '%s\n' "${*#eval }" >> "$LOG"; echo ok ;;
    *) exit 1 ;;
esac
H
    # primera revisión: aún podría estar arrastrándose, no se toca nada
    run python3 "$WM" reach 34
    [ "$output" = 0 ]
    [ ! -s "$LOG" ]
    # segunda revisión, misma posición: ya se soltó
    run python3 "$WM" reach 34
    [ "$output" = 3 ]
    grep -q 'hl.dsp.window.move({ x = 300, y = 84, window = "address:0xa" })' "$LOG"   # barra 50 + título 34
    grep -q 'hl.dsp.window.move({ x = 100, y = 50, window = "address:0xb" })' "$LOG"   # barra propia: solo la barra
    grep -q 'hl.dsp.window.move({ x = 1760, y = 200, window = "address:0xc" })' "$LOG" # casi fuera a la derecha
    ! grep -q '0xd\|0xe\|0xf' "$LOG" || false
}

@test "focus y una orden desconocida" {
    run python3 "$WM" focus 0xc
    [ "$status" -eq 0 ]
    grep -q 'address:0xc' "$LOG"
    run python3 "$WM" nada
    [ "$status" -eq 2 ]
}
