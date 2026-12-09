#!/usr/bin/env bats
# Revisión de ranitax-interfaz-26 / ranitax-desktop-21: aviso de actualizaciones que no tapa la bienvenida,
# widgets del escritorio solo en la pantalla principal, menú para varios íconos seleccionados y la shell
# real del usuario (con la integración de Kitty) detrás del saludo de la rana.
# Ejecutar dentro de WSL como builder, desde la raíz del repo:  bats tests/interfaz/

setup() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    Q=pkgs/ranitax-interfaz/files/ranitax
    KS=$PWD/pkgs/ranitax-desktop/root/usr/bin/ranitax-kitty-shell
    BIN=$BATS_TEST_TMPDIR/bin
    mkdir -p "$BIN"
    export PATH=$BIN:$PATH
    # shell falsa del usuario: dice con qué argumentos la abrieron
    printf '#!/usr/bin/env bash\necho "fakesh $*"\n' > "$BIN/fakesh"
    printf '#!/usr/bin/env bash\necho "kitten $*"\n' > "$BIN/kitten"
    printf '#!/usr/bin/env bash\necho "u:x:1000:1000::/home/u:%s"\n' "$BIN/fakesh" > "$BIN/getent"
    chmod +x "$BIN"/*
}

@test "actualizaciones: el aviso del primer inicio espera a que termine la bienvenida" {
    grep -q 'if (Settings.loaded && !Settings.ui.welcomed) return;' "$Q/services/Updates.qml"
    # y la bienvenida vuelve a pedir la revisión al terminar
    grep -q 'if (!win.live) Updates.checkFirstBoot();' "$Q/modules/welcome/Welcome.qml"
}

@test "escritorio: los widgets solo se crean en la pantalla principal" {
    grep -qF 'const ids = win.isPrimary && !Shell.gameMode ? win.widgets.map(o => o.id) : [];' "$Q/modules/desktop/DesktopIcons.qml"
}

@test "escritorio: clic derecho sobre varios íconos seleccionados abre y manda a la papelera en grupo" {
    local f=$Q/modules/desktop/DesktopIcons.qml
    grep -qF 'win.openMenu(inGroup && win.selectedFiles().length > 1 ? "\u0005" : ic.key' "$f"
    grep -q 'function openSelected()' "$f"
    grep -q 'function trashSelected()' "$f"
    grep -q 'f: () => win.trashSelected(), danger: true' "$f"
    # la papelera no entra en la selección de grupo
    grep -q 'selectedKeys.filter(k => !k.startsWith("\\u0001"))' "$f"
}

@test "escritorio: arrastrar un ícono de una selección mueve a todos (grilla y papelera)" {
    local f=$Q/modules/desktop/DesktopIcons.qml d=$Q/services/Desktop.qml
    # tomar un ícono seleccionado ya no vacía la selección
    grep -qF 'inGroup = win.selectedKeys.length > 1 && win.selectedKeys.indexOf(ic.key) >= 0;' "$f"
    grep -qF 'if (!inGroup) win.selectedKeys = [];' "$f"
    # los demás siguen al tomado mientras se arrastra
    grep -qF 'x: homeX + (follows ? win.dragDX : 0)' "$f"
    grep -qF 'Desktop.moveMany(win.selectedKeys, c - ic.slot[0], r - ic.slot[1], win.cols, win.rows, win.slots)' "$f"
    grep -qF 'if (group && win.selectedFiles().length > 1) win.trashSelected();' "$f"
    grep -qF 'function moveMany(names: var, dc: int, dr: int, cols: int, rows: int, current: var): void' "$d"
}

@test "kitty: el envoltorio abre la shell de passwd, no \$SHELL" {
    run env -u KITTY_PID SHELL=/bin/false "$KS"
    [ "$status" -eq 0 ]
    [ "$output" = "fakesh " ]
}

@test "kitty: dentro de Kitty usa kitten run-shell para no perder la integración" {
    run env KITTY_PID=1 "$KS"
    [ "$status" -eq 0 ]
    [ "$output" = "kitten run-shell --shell=$BIN/fakesh" ]
}

@test "kitty: con argumentos (kitty -e …) los pasa directo a la shell" {
    run env KITTY_PID=1 "$KS" -c 'echo hola'
    [ "$status" -eq 0 ]
    [ "$output" = "fakesh -c echo hola" ]
}

@test "kitty: el envoltorio es ejecutable en git" {
    git ls-files -s pkgs/ranitax-desktop/root/usr/bin/ranitax-kitty-shell | grep -q '^100755 '
}

@test "barra: el botón minimizar se puede tocar en 36 px aunque se vea de 24" {
    grep -A4 'id: minArea' "$Q/modules/bar/Bar.qml" | grep -q 'anchors.margins: -6'
}

@test "ventanas: la lista de apps con barra propia (CSD) es la misma en ranitax-wm y ranitax-tema" {
    python3 - <<'PY'
import re
wm = open("pkgs/ranitax-interfaz/bin/ranitax-wm", encoding="utf-8").read()
tema = open("pkgs/ranitax-interfaz/tema/ranitax-tema", encoding="utf-8").read()
qml_csd = "".join(re.findall(r'r"(.*?)"', re.search(r"CSD = re\.compile\((.*?)\)\n", wm, re.S).group(1)))
qml_exc = "".join(re.findall(r'r"(.*?)"', re.search(r"CSD_NO = re\.compile\((.*?)\)\n", wm, re.S).group(1)))
m = re.search(r'CSD_CLASSES = \((.*?)\)\n', tema, re.S).group(1)
py_csd = "".join(re.findall(r'r"(.*?)"', m))
py_exc = re.search(r'CSD_EXCEPTIONS = r"(.*?)"', tema).group(1)
assert qml_csd == py_csd, (qml_csd, py_csd)
assert qml_exc == py_exc, (qml_exc, py_exc)
PY
}
