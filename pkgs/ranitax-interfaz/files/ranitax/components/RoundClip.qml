import QtQuick
import QtQuick.Effects

// Recorte con esquinas redondeadas de verdad. «clip: true» solo recorta el rectángulo, así que lo que hay dentro
// (imágenes, vistas previas, degradados) se sale por las esquinas de una tarjeta redondeada.
// Uso, en el Rectangle redondeado:  layer.enabled: true; layer.effect: RoundClip { radius: <el mismo radius> }
MultiEffect {
    id: fx
    property real radius: 0

    maskEnabled: true
    maskSource: shape
    maskThresholdMin: 0.5
    maskSpreadAtMin: 1.0

    Rectangle {
        id: shape
        width: fx.width
        height: fx.height
        radius: fx.radius
        antialiasing: true
        visible: false
        layer.enabled: true
        layer.smooth: true
    }
}
