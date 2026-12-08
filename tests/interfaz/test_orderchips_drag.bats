#!/usr/bin/env bats
# MÓDULO 2 — OrderChips (reordenar la barra arrastrando): el chip no se sale del
# panel (clamp), el índice destino es estable (celda bajo el centro, no round de
# la esquina) y las duraciones salen de tokens de Theme, no de literales.

setup() {
    cd "$BATS_TEST_DIRNAME/../.." || exit 1
    OC=pkgs/ranitax-interfaz/files/ranitax/modules/personalize/OrderChips.qml
}

@test "dragPos se acota a los bordes útiles del panel (no se sale)" {
    grep -q 'oc.width - oc.cw' "$OC"
    grep -q 'oc.implicitHeight - oc.ch' "$OC"
    grep -qE 'Math.max\(0, Math.min\(maxX' "$OC"
    grep -qE 'Math.max\(0, Math.min\(maxY' "$OC"
}

@test "dragTo usa la celda bajo el CENTRO del chip (floor), no round de la esquina" {
    grep -q 'cx = dragPos.x + cw / 2' "$OC"
    grep -q 'cy = dragPos.y + ch / 2' "$OC"
    grep -q 'Math.floor(cx / pitchX)' "$OC"
    grep -q 'Math.floor(cy / pitchY)' "$OC"
    # ya no debe quedar el round de la esquina
    ! grep -q 'Math.round(dragPos.x' "$OC"
}

@test "el orden guardado es una permutación (splice out/in, sin dup ni pérdida)" {
    grep -q 'o.splice(dragFrom, 1)' "$OC"
    grep -q 'o.splice(dragTo, 0, m)' "$OC"
    # el orden siempre se normaliza contra allIds (ni ids inválidos ni faltantes)
    grep -q 'filter(id => allIds.includes(id))' "$OC"
}

@test "duraciones por tokens de Theme, sin literales numéricos" {
    ! grep -qE 'duration:[[:space:]]*[0-9]' "$OC"
    grep -q 'duration: Theme.animFast' "$OC"
}
