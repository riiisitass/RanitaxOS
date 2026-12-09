#!/usr/bin/env bats
# Escritorio: menú contextual, papelera, widgets, modo claro y transición de fondos.
# Ejecutar dentro de WSL como builder, desde la raíz del repo:  bats tests/interfaz/

setup() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    Q=pkgs/ranitax-interfaz/files/ranitax
    D=$Q/modules/desktop
    T=pkgs/ranitax-interfaz/tema
}

@test "menú del escritorio: la acción corre antes de cerrar (cerrar pone menuItem en null)" {
    grep -qF 'onClicked: { const d = row.modelData; d.f(); if (!d.keep) win.closeMenu(); }' "$D/DesktopIcons.qml"
    ! grep -qF 'win.closeMenu(); f();' "$D/DesktopIcons.qml" || false
}

@test "papelera: soltar un ícono sobre ella lo manda a la papelera" {
    grep -qF 'const t = win.slots["\u0001papelera"];' "$D/DesktopIcons.qml"
    grep -qF 'else ic.throwToTrash();' "$D/DesktopIcons.qml"
}

@test "papelera: el ícono vuela a la Papelera (también desde el menú) y recién ahí se mueve el archivo" {
    f="$D/DesktopIcons.qml"
    grep -qF 'f: () => win.menuItem.throwToTrash(), danger: true' "$f"
    grep -qF 'trashRequested(selectedFiles());' "$f"
    python3 - "$f" <<'PY'
import sys
s = open(sys.argv[1], encoding="utf-8").read()
fly = s[s.index("id: fly"):s.index("id: backTimer")]
assert "Desktop.toTrash(ic.path);" in fly and "trashIc.bump();" in fly
assert "Desktop.toTrash(win.menuItem.path)" not in s
PY
}

@test "papelera: si gio trash falla, se mueve a ~/.local/share/Trash con su .trashinfo" {
    command -v python3 >/dev/null || skip "falta python3"
    cmd=$(python3 - "$Q/services/Desktop.qml" <<'PY'
import json, re, sys
s = open(sys.argv[1], encoding="utf-8").read()
b = s[s.index("function toTrash"):]
b = b[b.index('["sh", "-c",') + 12:b.index('"sh", path]')]
print("".join(json.loads('"' + p + '"') for p in re.findall(r'"((?:[^"\\]|\\.)*)"', b)))
PY
)
    export HOME=$BATS_TEST_TMPDIR/home XDG_DATA_HOME=
    mkdir -p "$HOME/Escritorio/Nueva carpeta/sub" "$BATS_TEST_TMPDIR/bin"
    printf '#!/bin/sh\nexit 1\n' > "$BATS_TEST_TMPDIR/bin/gio"
    chmod +x "$BATS_TEST_TMPDIR/bin/gio"
    PATH=$BATS_TEST_TMPDIR/bin:$PATH sh -c "$cmd" sh "$HOME/Escritorio/Nueva carpeta"
    [ ! -e "$HOME/Escritorio/Nueva carpeta" ]
    [ -d "$HOME/.local/share/Trash/files/Nueva carpeta/sub" ]
    grep -qF 'Path=' "$HOME/.local/share/Trash/info/Nueva carpeta.trashinfo"
    grep -qF 'Nueva%20carpeta' "$HOME/.local/share/Trash/info/Nueva carpeta.trashinfo"
}

@test "widgets: un elemento por id (agregar, mover o quitar uno no recrea los demás)" {
    grep -qF 'ListModel { id: widgetIds }' "$D/DesktopIcons.qml"
    grep -qF 'model: widgetIds' "$D/DesktopIcons.qml"
    ! grep -qF 'model: win.isPrimary ? win.widgets : []' "$D/DesktopIcons.qml" || false
    # tras arrastrar, la posición vuelve a seguir a lo guardado
    grep -qF 'w.x = Qt.binding(() => w.homeX)' "$D/DesktopWidget.qml"
}

@test "modo claro: el estilo Ranitax usa su paleta clara verde (no la violeta de la base)" {
    python3 - "$T/paleta-ranitax.json" <<'PY'
import json, sys
p = json.load(open(sys.argv[1]))
assert set(p["light"]) == set(p["dark"])
assert p["light"]["primary"].lower() == "#2f7a45"
PY
    export HOME=$BATS_TEST_TMPDIR/home RANITAX_DEV=1 RANITAX_SHARE=$T RANITAX_SYSTEM_SETTINGS=$T/settings.json
    export XDG_CONFIG_HOME=$HOME/.config XDG_STATE_HOME=$HOME/.local/state XDG_DATA_HOME=$HOME/.local/share
    mkdir -p "$HOME"
    run python3 "$T/ranitax-tema" set appearance.mode light
    [ "$status" -eq 0 ]
    grep -q '"primary": "#2f7a45"' "$XDG_STATE_HOME/ranitax/colors.json"
    grep -q '"mode": "light"' "$XDG_STATE_HOME/ranitax/colors.json"
}

@test "modo claro: sobre el cristal los velos son oscuros y los colores se funden al cambiar" {
    grep -qF 'readonly property color veil: dark ? "white"' "$Q/services/Theme.qml"
    grep -qF 'Behavior on surface { ColorAnimation' "$Q/services/Theme.qml"
    grep -qF 'Behavior on fg { ColorAnimation' "$Q/services/Theme.qml"
}

@test "fondos: el cambio es un fundido de opacidad, sin MultiEffect ni máscara" {
    ! grep -q 'MultiEffect\|maskSource\|QtQuick.Effects' "$Q/modules/Background.qml" || false
    grep -qF 'property: "opacity"' "$Q/modules/Background.qml"
}

@test "modo claro: el cristal es lechoso (texto oscuro legible); la isla y la bienvenida conservan el suyo" {
    grep -qF 'property bool lightGlass: !Theme.dark' "$Q/components/Glass.qml"
    grep -qF 'root.lightGlass ? Math.max(root.tint, 0.55)' "$Q/components/Glass.qml"
    grep -qF 'lightGlass: false' "$Q/modules/island/Island.qml"
    grep -qF 'lightGlass: false' "$Q/modules/welcome/Welcome.qml"
    ! grep -q 'Atomic.on ? Qt.rgba(1, 1, 1' "$Q/modules/session/SessionMenu.qml" "$D/DesktopIcons.qml" || false
}
