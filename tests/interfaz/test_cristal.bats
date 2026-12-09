#!/usr/bin/env bats
# Modo Cristal (Atomic): borde especular, encendido sólido, jerarquía de vidrio y música en el bloqueo.

setup() { Q="$BATS_TEST_DIRNAME/../../pkgs/ranitax-interfaz/files/ranitax"; }

@test "cristal: tarjetas con borde especular y menos oscuras; lo encendido va en relleno sólido" {
    grep -q 'GlassRim { anchors.fill: parent; visible: card.glassOn' "$Q/components/Card.qml"
    grep -q 'property real glassDim: 0.72' "$Q/components/Card.qml"
    grep -q 'readonly property color activeFill: Atomic.on ? primary : primaryContainer' "$Q/services/Theme.qml"
    grep -q 'color: on ? Theme.activeFill' "$Q/components/ToggleTile.qml"
    ! grep -q '#[0-9a-fA-F]\{6\}' "$Q/components/GlassRim.qml" "$Q/components/QSlider.qml" "$Q/modules/lock/cards/LockMusicPill.qml" || false
}

@test "cristal: deslizadores en píldora gruesa con el ícono adentro" {
    grep -q 'implicitHeight: 48' "$Q/components/QSlider.qml"
    grep -q 'onClicked: root.iconClicked()' "$Q/components/QSlider.qml"
}

@test "cristal: Personalizar y la Tienda con lateral translúcido y contenido casi sólido" {
    for f in "$Q/modules/personalize/Personalize.qml" "$Q/modules/store/StoreWindow.qml"; do
        grep -q 'color: Atomic.on ? Theme.alpha(Theme.surface, 0.55) : Theme.surface' "$f"
        grep -q 'color: Theme.alpha(Theme.surface, 0.9)' "$f"
    done
}

@test "bloqueo: cápsula de música bajo la hora, tinte de la carátula sin MultiEffect y apagado en VirtualBox" {
    grep -q 'LockMusicPill {' "$Q/modules/lock/LockSurface.qml"
    grep -q 'lowPower: root.lowPower' "$Q/modules/lock/LockSurface.qml"
    for f in "$Q/modules/lock/cards/LockMusicPill.qml" "$Q/modules/lock/cards/MediaCard.qml"; do
        ! grep -q 'MultiEffect {' "$f" || false
        grep -q 'lowPower ? "" :' "$f"
    done
}
