import QtQuick
import Quickshell
import Quickshell.Services.UPower
import QtQuick.Effects
import qs.services

// «Charca viva» (ranitax:live): una charca de noche con estrellas, bruma de colores,
// luciérnagas, juncos que se mecen y la rana sobre su nenúfar, con ondas en el agua.
// Solo Rectangles e Image (nada de QtQuick.Shapes, que tumba a Qt con el render por
// software de las máquinas virtuales). `running` lo pausa (juegos, pantalla completa).
Item {
    id: root

    property bool running: true
    property real time: 0
    readonly property real u: Math.min(width, height) / 1080   // escala: a 1080 px de alto vale 1
    readonly property bool software: Quickshell.env("QT_QUICK_BACKEND") === "software"
    readonly property var battery: UPower.displayDevice
    readonly property bool onLowBattery: (battery?.isLaptopBattery ?? false) && (battery?.percentage ?? 1) < 0.30
                                         && battery?.state !== UPowerDeviceState.Charging
    // sin tarjeta gráfica (VM) o batería < 30 %: 20 fps y menos piezas
    readonly property bool lowPower: software || onLowBattery
                                     || Quickshell.env("RANITAX_VIRTUALBOX") === "1"
                                     || Quickshell.env("LIBGL_ALWAYS_SOFTWARE") === "1"
                                     || Quickshell.env("RANITAX_APPS_GL_SOFTWARE") === "1"
                                     || !!Quickshell.env("RANITAX_SOFTWARE_GL")
    FrameAnimation {
        running: root.running && root.visible && !root.lowPower
        onTriggered: root.time += frameTime
    }
    Timer {
        running: root.running && root.visible && root.lowPower
        interval: 50; repeat: true
        onTriggered: root.time += 0.05
    }

    // paleta de la rana (la misma de colors.conf)
    readonly property color cRana: "#84b98e"
    readonly property color cRanaClaro: "#b6dcbc"
    readonly property color cRanaOscuro: "#3f6a4b"
    readonly property color cAzul: "#7aa2f7"
    readonly property color cAmbar: "#e0af68"
    readonly property color cLuna: "#eef2ff"
    readonly property real horizon: height * 0.6          // línea entre cielo y agua

    // pseudoaleatorio fijo por índice (las piezas no saltan de sitio entre cuadros)
    function rnd(i: int, k: real): real { const s = Math.sin(i * 12.9898 + k * 78.233) * 43758.5453; return s - Math.floor(s); }

    // mancha de luz muy difusa: se dibuja en pequeño (128 px), se desenfoca y se amplía,
    // así no se le notan los bordes por grande que sea. Necesita gráfica (MultiEffect).
    component SoftBlob: Item {
        id: blob
        property color c
        property real o: 1
        visible: !root.software
        // la opacidad va por fuera de la capa: si cambia (el halo de la luna late), el desenfoque
        // no se vuelve a calcular en cada cuadro
        opacity: o
        Item {
            width: 128; height: 128
            anchors.centerIn: parent
            transform: Scale { origin.x: 64; origin.y: 64; xScale: blob.width / 128; yScale: blob.height / 128 }
            layer.enabled: blob.visible
            layer.smooth: true
            Rectangle {
                anchors.centerIn: parent
                width: 48; height: 48; radius: 24
                color: blob.c
                layer.enabled: blob.visible
                layer.effect: MultiEffect { blurEnabled: true; blur: 1.0; blurMax: 32 }
            }
        }
    }

    // cielo y agua
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "#141622" }
            GradientStop { position: 0.6; color: "#1a1b26" }
            GradientStop { position: 1; color: "#24283b" }
        }
    }

    // estrellas que titilan, solo en el cielo
    Repeater {
        model: root.lowPower ? 45 : 110
        Rectangle {
            required property int index
            readonly property real sz: (1 + root.rnd(index, 3) * 2) * Math.max(1, root.u)
            x: root.rnd(index, 1) * root.width
            y: Math.pow(root.rnd(index, 2), 1.4) * root.horizon * 0.95
            width: sz; height: sz; radius: sz / 2
            color: root.rnd(index, 5) > 0.82 ? root.cRanaClaro : root.cLuna
            opacity: (0.2 + 0.5 * root.rnd(index, 4)) * (0.65 + 0.35 * Math.sin(root.time * (0.5 + root.rnd(index, 6) * 1.3) + index))
        }
    }

    // luna (arriba a la derecha, lejos de la barra y de las ventanas) y su halo
    Item {
        id: moon
        readonly property real sz: 74 * root.u
        x: root.width * 0.8 - sz / 2; y: root.height * 0.14
        width: sz; height: sz
        SoftBlob {
            anchors.centerIn: parent
            width: moon.sz * 4.5; height: width
            c: root.cLuna; o: 0.22 + 0.04 * Math.sin(root.time * 0.7)
        }
        // por software (sin efectos): un solo anillo tenue
        Rectangle {
            visible: root.software
            anchors.centerIn: parent
            width: moon.sz * 1.8; height: width; radius: width / 2
            color: root.cLuna; opacity: 0.08
        }
        Rectangle { anchors.fill: parent; radius: width / 2; color: root.cLuna; opacity: 0.92 }
    }

    // bruma de colores que deriva lenta sobre el agua
    Repeater {
        model: [
            { c: root.cRana, x: 0.22, y: 0.66, r: 0.55, s: 0.05, o: 0.16 },
            { c: root.cAzul, x: 0.7, y: 0.58, r: 0.62, s: 0.04, o: 0.14 },
            { c: root.cAmbar, x: 0.48, y: 0.9, r: 0.4, s: 0.06, o: 0.08 },
            { c: root.cRanaClaro, x: 0.9, y: 0.82, r: 0.36, s: 0.05, o: 0.1 },
        ]
        Item {
            id: mist
            required property var modelData
            required property int index
            width: root.width * modelData.r; height: width * 0.5
            x: root.width * modelData.x - width / 2 + Math.sin(root.time * modelData.s + index * 1.7) * root.width * 0.05
            y: root.height * modelData.y - height / 2 + Math.cos(root.time * modelData.s * 0.8 + index) * root.height * 0.02
            visible: !root.software   // por software no hay desenfoque: mejor sin bruma que con óvalos duros
            SoftBlob { anchors.fill: parent; c: mist.modelData.c; o: mist.modelData.o * 1.6 }
        }
    }

    // reflejo de la luna: rayas cortas que brillan sobre el agua
    Repeater {
        model: root.lowPower ? 6 : 10
        Rectangle {
            required property int index
            readonly property real w0: (90 - index * 6) * root.u
            width: w0 * (0.7 + 0.3 * Math.sin(root.time * 1.1 + index * 1.9))
            height: Math.max(2, 3 * root.u); radius: height / 2
            x: root.width * 0.8 - width / 2 + Math.sin(root.time * 0.6 + index) * 8 * root.u
            y: root.horizon + 14 * root.u + index * 15 * root.u
            color: root.cLuna
            opacity: 0.22 * (1 - index / 12) * (0.6 + 0.4 * Math.sin(root.time * 1.7 + index * 2.3))
        }
    }

    // la orilla: una franja oscura y suave en el horizonte
    Rectangle {
        x: 0; width: root.width; y: root.horizon - 2 * root.u; height: 26 * root.u
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(0.08, 0.09, 0.13, 0.85) }
            GradientStop { position: 1; color: "transparent" }
        }
    }

    // ondas en el agua alrededor del nenúfar (óvalos que crecen y se apagan)
    Repeater {
        model: 3
        Rectangle {
            required property int index
            readonly property real p: (root.time * 0.18 + index / 3) % 1
            readonly property real w0: pad.width * (1.1 + p * 2.6)
            x: pad.x + pad.width / 2 - w0 / 2
            y: pad.y + pad.height / 2 - w0 / 2
            width: w0; height: w0; radius: w0 / 2
            color: "transparent"
            border.color: root.cRanaClaro
            border.width: Math.max(1, 2.5 * root.u)
            opacity: 0.32 * (1 - p) * Math.min(1, p * 6)
            transform: Scale { origin.x: width / 2; origin.y: height / 2; yScale: 0.26 }
        }
    }

    // hoja de nenúfar (assets/nenufar.svg) vista en perspectiva: se gira la hoja y luego se aplasta en
    // vertical, como una hoja que flota en el agua. Es una imagen: casi no gasta CPU.
    component LilyPad: Item {
        id: lp
        property real giro: 0
        height: width * 0.36
        Item {
            width: lp.width; height: lp.width
            anchors.centerIn: parent
            transform: Scale { origin.x: lp.width / 2; origin.y: lp.width / 2; yScale: 0.36 }
            Image {
                anchors.fill: parent
                source: Quickshell.shellDir + "/assets/nenufar.svg"
                sourceSize: Qt.size(256, 256)
                smooth: true
                rotation: lp.giro + Math.sin(root.time * 0.15 + lp.giro) * 4
            }
        }
    }

    // nenúfares pequeños que flotan (uno con su flor)
    Repeater {
        model: [{ x: 0.16, y: 0.84, s: 0.8, g: 40 }, { x: 0.56, y: 0.93, s: 0.6, g: 200, flor: true },
                { x: 0.88, y: 0.72, s: 0.45, g: 300 }, { x: 0.36, y: 0.71, s: 0.35, g: 120 }]
        LilyPad {
            id: small
            required property var modelData
            required property int index
            width: 190 * root.u * modelData.s
            giro: modelData.g
            x: root.width * modelData.x - width / 2 + Math.sin(root.time * 0.3 + index * 2) * 6 * root.u
            y: root.height * modelData.y + Math.sin(root.time * 0.8 + index) * 2 * root.u
            opacity: 0.9
            Image {
                visible: !!small.modelData.flor
                width: small.width * 0.42; height: width
                x: small.width * 0.3; y: small.height * 0.5 - height * 0.85
                source: Quickshell.shellDir + "/assets/loto.svg"
                sourceSize: Qt.size(128, 128)
            }
        }
    }

    // el nenúfar de la rana (abajo a la derecha: el centro y arriba quedan libres para las ventanas)
    LilyPad {
        id: pad
        readonly property real bob: Math.sin(root.time * 0.9) * 4 * root.u
        width: 360 * root.u
        giro: 100
        x: root.width * 0.7 - width / 2
        y: root.height * 0.79 + bob
    }

    // la rana sobre el nenúfar, con un balanceo leve
    Image {
        id: frog
        width: 210 * root.u; height: width
        x: pad.x + pad.width / 2 - width / 2
        y: pad.y + pad.height * 0.5 - height * 0.9
        source: Quickshell.shellDir + "/assets/marca-ranitax.svg"
        sourceSize: Qt.size(Math.ceil(width) * 2, Math.ceil(height) * 2)
        smooth: true
        rotation: Math.sin(root.time * 0.45) * 1.5
        transformOrigin: Item.Bottom
    }

    // juncos que se mecen en las orillas (siluetas en primer plano)
    Repeater {
        model: root.lowPower ? 10 : 18
        Item {
            id: reed
            required property int index
            readonly property bool westBank: index % 2 === 0
            readonly property real h0: root.height * (0.14 + root.rnd(index, 7) * 0.2)
            width: Math.max(3, (4 + root.rnd(index, 8) * 3) * root.u); height: h0
            x: (westBank ? root.rnd(index, 9) * 0.11 : 0.89 + root.rnd(index, 9) * 0.11) * root.width
            y: root.height - h0 + 6 * root.u
            transformOrigin: Item.Bottom
            rotation: (westBank ? -3 : 3) + Math.sin(root.time * (0.5 + root.rnd(index, 10) * 0.4) + index) * 2.2
            Rectangle { anchors.fill: parent; radius: width / 2; color: "#141622" }
            // espiga de algunos juncos
            Rectangle {
                visible: root.rnd(reed.index, 11) > 0.45
                width: reed.width * 2.6; height: 46 * root.u; radius: width / 2
                anchors.horizontalCenter: parent.horizontalCenter
                y: -height * 0.3
                color: "#2f344d"
            }
        }
    }

    // luciérnagas: vagan por la mitad de abajo y laten con luz cálida
    Repeater {
        model: root.lowPower ? 14 : 30
        Item {
            id: fly
            required property int index
            readonly property real sz: (5 + root.rnd(index, 12) * 4) * root.u
            readonly property real sp: 0.18 + root.rnd(index, 13) * 0.3
            readonly property real glow: Math.pow(Math.max(0, Math.sin(root.time * (0.7 + root.rnd(index, 14)) + index * 3.1)), 2)
            x: root.rnd(index, 15) * root.width + Math.sin(root.time * sp + index) * 50 * root.u
            y: root.height * (0.42 + root.rnd(index, 16) * 0.5) + Math.cos(root.time * sp * 1.3 + index * 0.7) * 26 * root.u
            width: sz; height: sz
            readonly property color c: root.rnd(index, 17) > 0.4 ? root.cAmbar : root.cRanaClaro
            Rectangle {
                anchors.centerIn: parent
                width: fly.sz * 5; height: width; radius: width / 2
                color: fly.c
                opacity: 0.12 * fly.glow
            }
            Rectangle {
                anchors.fill: parent; radius: width / 2
                color: fly.c
                opacity: 0.15 + 0.85 * fly.glow
            }
        }
    }

    // viñeta suave
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 0.25) }
            GradientStop { position: 0.25; color: "transparent" }
            GradientStop { position: 0.75; color: "transparent" }
            GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.3) }
        }
    }
}
