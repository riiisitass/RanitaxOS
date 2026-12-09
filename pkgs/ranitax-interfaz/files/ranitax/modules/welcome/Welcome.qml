import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services
import qs.components

// Bienvenida del primer inicio (después de instalar): en 2 pasos se elige cómo se ve el
// escritorio (estilo) y luego los colores y el fondo. Todo se aplica al instante y se puede
// cambiar después en Personalizar. No aparece en el sistema en vivo.
// Para probar: qs ipc call welcome open
PanelWindow {
    id: win

    property bool open: false
    property real progress: 0
    property int step: 0
    property int stepDir: 1
    property string chosen: "ranitax"
    property bool live: true                         // hasta saber si es el sistema en vivo
    property string profileNote: ""
    property real titleShift: 0
    property real frogHop: 1
    property real rippleP: 0
    property real finishBurst: 0

    function goStep(target: int): void {
        const next = Math.max(0, Math.min(4, target));
        if (next === step) return;
        stepDir = next > step ? 1 : -1;
        step = next;
        titleAnim.restart();
        frogPulse.restart();
    }
    function celebrate(): void {
        frogPulse.restart();
        rippleAnim.restart();
    }

    readonly property string wallDir: Quickshell.env("RANITAX_WALLPAPERS") || "/usr/share/backgrounds/ranitax"
    readonly property string frog: wallDir + "/charca.png"

    visible: open || progress > 0.001
    screen: Wm.screen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "ranitax-welcome"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"

    onOpenChanged: {
        anim.to = open ? 1 : 0;
        anim.duration = open ? 700 : 260;
        anim.easing.type = open ? Easing.OutCubic : Easing.InCubic;
        anim.restart();
    }
    NumberAnimation { id: anim; target: win; property: "progress" }
    function stage(i: int): real { return Math.max(0, Math.min(1, (progress - 0.10 - i * 0.08) / 0.42)); }

    // Se abre sola la primera vez (también en sesión en vivo para elegir estilo/perfil al instante;
    // en vivo nunca instala paquetes con pacman).
    Process {
        running: true
        command: ["sh", "-c", "test -d /run/archiso && echo live || echo installed"]
        stdout: StdioCollector {
            onStreamFinished: {
                win.live = text.trim() === "live";
                if (Shell.welcomeRequested) win.show();
                else if (!Settings.ui.welcomed) openTimer.start();
            }
        }
    }
    Timer { id: openTimer; interval: 1400; onTriggered: win.show() }

    SequentialAnimation {
        id: titleAnim
        PropertyAction { target: win; property: "titleShift"; value: 14 }
        NumberAnimation { target: win; property: "titleShift"; to: 0; duration: 280; easing.type: Easing.OutCubic }
    }
    SequentialAnimation {
        id: frogPulse
        NumberAnimation { target: win; property: "frogHop"; to: 1.16; duration: 150; easing.type: Easing.OutQuad }
        NumberAnimation { target: win; property: "frogHop"; to: 0.94; duration: 120; easing.type: Easing.InOutQuad }
        NumberAnimation { target: win; property: "frogHop"; to: 1.0; duration: 220; easing.type: Easing.OutBack }
    }
    SequentialAnimation {
        id: rippleAnim
        PropertyAction { target: win; property: "rippleP"; value: 0.01 }
        NumberAnimation { target: win; property: "rippleP"; to: 1.0; duration: 680; easing.type: Easing.OutCubic }
        PropertyAction { target: win; property: "rippleP"; value: 0 }
    }
    SequentialAnimation {
        id: finishAnim
        PropertyAction { target: win; property: "finishBurst"; value: 0.01 }
        NumberAnimation { target: win; property: "finishBurst"; to: 1.0; duration: 360; easing.type: Easing.OutCubic }
        ScriptAction { script: { win.finishBurst = 0; win.open = false; } }
    }

    // Contenedor de paso con transición direccional (desliza + fundido + escala sutil)
    component StepPane: Item {
        id: pane
        property int idx: 0
        readonly property bool active: win.step === idx
        anchors.fill: parent
        visible: opacity > 0.01
        enabled: active
        opacity: active ? 1 : 0
        scale: active ? 1 : 0.96
        transform: Translate {
            x: pane.active ? 0 : (pane.idx > win.step ? 56 : -56)
            Behavior on x { NumberAnimation { duration: 340; easing.type: Easing.OutCubic } }
        }
        Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
    }

    // Capa de Cristal Líquido estilo Apple cuando Atomic.on está activo
    component GlassSheen: Item {
        id: gs
        property real radius: 24
        property bool selected: false
        property bool hovered: false
        property bool activePane: true
        anchors.fill: parent
        visible: Atomic.on

        Loader {
            anchors.fill: parent
            active: Atomic.on && gs.activePane && win.visible
            sourceComponent: Glass {
                radius: gs.radius
                bevel: Math.min(24, gs.radius * 0.85)
                refr: 22
                dim: Theme.dark ? (gs.selected ? 0.68 : gs.hovered ? 0.62 : 0.56) : (gs.selected ? 0.90 : 0.86)
                tint: Theme.dark ? (gs.selected ? 0.05 : 0.03) : (gs.selected ? 0.18 : 0.14)
                glow: gs.selected ? 0.24 : gs.hovered ? 0.12 : 0
                liquid: false
                lightGlass: false
            }
        }
        Rectangle {
            anchors.fill: parent
            radius: gs.radius
            gradient: Gradient {
                GradientStop {
                    position: 0.0
                    color: gs.selected ? Theme.alpha(Theme.primary, Theme.dark ? 0.20 : 0.16)
                         : Qt.rgba(1, 1, 1, Theme.dark ? (gs.hovered ? 0.14 : 0.09) : (gs.hovered ? 0.30 : 0.22))
                }
                GradientStop {
                    position: 0.42
                    color: gs.selected ? Theme.alpha(Theme.primary, 0.06)
                         : Qt.rgba(1, 1, 1, Theme.dark ? (gs.hovered ? 0.04 : 0.02) : 0.08)
                }
                GradientStop {
                    position: 1.0
                    color: Theme.dark ? Qt.rgba(0, 0, 0, gs.selected ? 0.10 : 0.18) : Qt.rgba(1, 1, 1, 0.04)
                }
            }
        }
        Rectangle {
            anchors.top: parent.top
            anchors.topMargin: 1
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.max(0, parent.width - gs.radius * 1.4)
            height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.28; color: Qt.rgba(1, 1, 1, gs.selected ? 0.58 : 0.44) }
                GradientStop { position: 0.50; color: Qt.rgba(1, 1, 1, gs.selected ? 0.72 : 0.58) }
                GradientStop { position: 0.72; color: Qt.rgba(1, 1, 1, gs.selected ? 0.46 : 0.34) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }

    // si en el paso 2 eligió fondo o colores, Serpantium los respeta (no pone su fondo rosado)
    property bool lookTouched: false
    function show(): void { lookTouched = false; stepDir = 1; step = 0; profileNote = ""; chosen = Settings.ui.style === "custom" ? "ranitax" : chosen; open = true; celebrate(); }
    function finish(): void {
        if (finishAnim.running) return;
        Sounds.stopPreview();
        Settings.setUi("welcomed", true);
        // una instalación nueva ya ve todo en la bienvenida: las novedades de esta versión quedan vistas
        Settings.setUi("lastVersion", Shell.novedades);
        // el perfil elegido en el paso 1: widgets y apps que falten (no en la sesión en vivo)
        if (Settings.ui.profile) Profiles.applyExtras(Settings.ui.profile, !win.live);
        // si hay una NVIDIA sin su driver, se ofrece instalarlo apenas termina la bienvenida
        Quickshell.execDetached(["ranitax-centro", "drivers"]);
        if (!win.live) Updates.checkFirstBoot();
        applyIcons();
        finishAnim.start();
    }

    // El IPC «welcome» vive en shell.qml (esta ventana se carga solo cuando hace falta)
    Component.onCompleted: Shell.welcome = win
    Component.onDestruction: if (Shell.welcome === win) Shell.welcome = null
    // al terminar de cerrarse, se descarga (si ya se completó)
    onProgressChanged: if (!open && progress <= 0.001 && Settings.ui.welcomed) Shell.welcomeRequested = false

    // ---------------------------------------------------------------- estilos (paso 1)
    // Usan los mismos valores que los estilos de un clic de Personalizar (styles/*.json).
    readonly property var options: [
        { id: "windows", name: "Windows", tag: "Lo de siempre",
          desc: "Barra pegada abajo con los íconos a la izquierda. Como siempre.",
          style: "clasico", values: { appearance: { panelOpacity: 0.95 }, layout: { style: "single" },
                                      dock: { floating: false, align: "left" }, windows: { corners: "sharp", animations: "fast" } } },
        { id: "ranitax", name: "Ranitax", tag: "Recomendado",
          desc: "El de la casa: verde rana, esquinas redondas y la charca de fondo.",
          style: "ranitax", values: Settings.ranitaxStyle },
        { id: "noche", name: "Noche", tag: "",
          desc: "Barra flotante, dock y los colores de tu fondo.",
          style: "noche", values: { appearance: { dynamicColors: true, wallpaper: Settings.neutralWall } } },
        { id: "macos", name: "macOS", tag: "",
          desc: "Barra arriba y un dock centrado, limpio y elegante.",
          style: "muelle", values: { layout: { style: "split", topBar: { floating: false, showApp: true } },
                                     dock: { floating: true, align: "center", size: "large", showSearch: false },
                                     windows: { corners: "round", buttonsLeft: true, animations: "smooth" } } },
        { id: "minimal", name: "Minimal", tag: "",
          desc: "Claro y limpio: el dock se esconde solo.",
          style: "minimal", values: { appearance: { mode: "light", panelOpacity: 0.92 },
                                      layout: { topBar: { floating: true, showApp: false } },
                                      dock: { autohide: true, showSearch: false },
                                      windows: { corners: "round", animations: "smooth", openAnimation: "fade" } } },
    ]
    function pickProfile(id: string): void {
        const p = Profiles.get(id);
        if (!p) return;
        Settings.setUi("profile", id);
        Profiles.applyLook(id);                       // se ve al instante detrás
        chosen = p.welcome;                           // la tarjeta de estilo que corresponde (Gaming no tiene)
        profileNote = "Perfil " + p.name + " aplicado · " + p.desc;
        celebrate();
    }
    function pick(id: string): void {
        const o = options.find(x => x.id === id);
        if (!o) return;
        chosen = id;
        Settings.applyStyle(o.style, o.values);     // se ve al instante detrás
        celebrate();
    }

    // ---------------------------------------------------------------- fondo vivo (aurora de charca + luciérnagas)
    readonly property bool lowFx: Quickshell.env("RANITAX_VIRTUALBOX") === "1"
    Rectangle { anchors.fill: parent; color: Theme.surface; opacity: Math.min(1, win.progress * 1.4) }
    Image {
        anchors.fill: parent
        opacity: (Atomic.on ? (win.lowFx ? 0.56 : 0.72) : (win.lowFx ? 0.35 : 0.55)) * Math.min(1, win.progress * 1.4)
        fillMode: Image.PreserveAspectCrop
        source: Atomic.on && Atomic.blurUrl ? Atomic.blurUrl : Settings.stillUrl(Settings.appearance.wallpaper)
        sourceSize: Qt.size(960, 540)
        asynchronous: true
        cache: false
        layer.enabled: !win.lowFx && !(Atomic.on && Atomic.blurUrl !== "")
        layer.effect: MultiEffect { blurEnabled: true; blur: 1.0; blurMax: 64; saturation: -0.2 }
    }
    Rectangle { anchors.fill: parent; color: Atomic.on ? Theme.alpha(Theme.surface, win.lowFx ? 0.38 : 0.30) : Theme.alpha(Theme.surface, win.lowFx ? 0.68 : 0.54); opacity: Math.min(1, win.progress * 1.4) }
    // Halos suaves ambientales que respiran lentamente en el fondo (solo mientras está abierta)
    Item {
        anchors.fill: parent
        opacity: win.progress * (win.lowFx ? 0.45 : 0.85)
        clip: true
        Item {
            id: orbA
            width: Math.min(win.width, win.height) * 0.78; height: width
            x: win.width * 0.04; y: -height * 0.36
            Repeater {
                model: 3
                Rectangle {
                    required property int index
                    anchors.centerIn: parent
                    width: parent.width * (1 - index * 0.28); height: width; radius: width / 2
                    color: Theme.alpha(Theme.primary, 0.032)
                }
            }
            SequentialAnimation on x {
                running: win.open && !win.lowFx; loops: Animation.Infinite
                NumberAnimation { to: win.width * 0.14; duration: 7500; easing.type: Easing.InOutSine }
                NumberAnimation { to: win.width * 0.04; duration: 7500; easing.type: Easing.InOutSine }
            }
        }
        Item {
            id: orbB
            width: Math.min(win.width, win.height) * 0.72; height: width
            x: win.width * 0.54; y: win.height * 0.48
            Repeater {
                model: 3
                Rectangle {
                    required property int index
                    anchors.centerIn: parent
                    width: parent.width * (1 - index * 0.28); height: width; radius: width / 2
                    color: Theme.alpha(Theme.brandIndigo, 0.032)
                }
            }
            SequentialAnimation on y {
                running: win.open && !win.lowFx; loops: Animation.Infinite
                NumberAnimation { to: win.height * 0.40; duration: 8800; easing.type: Easing.InOutSine }
                NumberAnimation { to: win.height * 0.48; duration: 8800; easing.type: Easing.InOutSine }
            }
        }
        // Luciérnagas sutiles flotando sobre la charca (solo fuera de VM)
        Repeater {
            model: win.lowFx ? 0 : 10
            Rectangle {
                id: ff
                required property int index
                readonly property real seed: (index * 37 % 100) / 100
                width: 4 + (index % 3) * 2; height: width; radius: width / 2
                color: index % 3 === 0 ? Theme.tertiary : Theme.primary
                x: win.width * (0.08 + 0.84 * seed)
                property real lift: 0
                y: win.height * (0.25 + 0.68 * ((index * 53 % 100) / 100)) - lift * 90
                opacity: Math.sin(lift * Math.PI) * 0.55
                SequentialAnimation {
                    running: win.open && !win.lowFx; loops: Animation.Infinite
                    PauseAnimation { duration: ff.index * 420 }
                    NumberAnimation { target: ff; property: "lift"; from: 0; to: 1; duration: 4800 + (ff.index % 4) * 900; easing.type: Easing.InOutSine }
                }
            }
        }
    }
    MouseArea { anchors.fill: parent }   // no deja tocar el escritorio de atrás

    // ---------------------------------------------------------------- encabezado
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height * (win.height < 820 ? 0.05 : 0.085))
        spacing: win.height < 820 ? 8 : 12
        opacity: win.stage(0)
        transform: Translate { y: (1 - win.stage(0)) * -24 }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 14
            Item {
                width: 52; height: 52
                anchors.verticalCenter: parent.verticalCenter
                // onda expansiva de charca al elegir perfil/estilo
                Rectangle {
                    anchors.centerIn: parent
                    width: 52 + win.rippleP * 64; height: width; radius: width / 2
                    color: "transparent"
                    border.width: 2
                    border.color: Theme.alpha(Theme.primary, Math.max(0, (1 - win.rippleP) * 0.75))
                    visible: win.rippleP > 0.01
                }
                Rectangle {
                    anchors.fill: parent; radius: 26
                    color: Theme.alpha(Theme.primary, 0.16)
                    border.width: 1; border.color: Theme.alpha(Theme.primary, 0.4)
                    scale: win.frogHop
                    Image { anchors.centerIn: parent; source: Theme.mark; width: 34; height: 34; sourceSize: Qt.size(68, 68) }
                }
            }
            Txt {
                anchors.verticalCenter: parent.verticalCenter
                text: "¡Bienvenido a RanitaxOS!"
                color: Theme.primary
                font.pixelSize: 24; font.weight: Font.DemiBold
                verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
            }
        }
        Txt {
            anchors.horizontalCenter: parent.horizontalCenter
            text: ["Elige cómo se ve tu escritorio", "Elige tus colores y tu fondo", "Elige la forma de tu escritorio",
                   "Elige cómo suena tu escritorio", "Elige tus íconos"][win.step]
            color: Theme.fg; font.pixelSize: Math.min(56, Math.round(win.height * 0.052)); font.weight: Font.Black
            opacity: 1 - (win.titleShift / 24)
            transform: Translate { y: win.titleShift }
            verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
        }
        Txt {
            visible: win.step !== 0
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Puedes cambiarlo cuando quieras desde Personalizar."
            color: Theme.fgMuted; font.pixelSize: 19
            opacity: 1 - (win.titleShift / 24)
            verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
        }
        // Paso 1: el perfil («¿para qué usas tu PC?») elige el estilo de una vez (services/Profiles.qml)
        Column {
            visible: win.step === 0
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 10
                Txt { anchors.verticalCenter: parent.verticalCenter; text: "¿Para qué usas tu PC?"; color: Theme.fgMuted; font.pixelSize: 18; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight }
                Repeater {
                    model: Profiles.list
                    PillButton {
                        required property var modelData
                        anchors.verticalCenter: parent.verticalCenter
                        icon: modelData.icon
                        text: modelData.name
                        strong: Settings.ui.profile === modelData.id
                        onClicked: win.pickProfile(modelData.id)
                    }
                }
            }
            Txt {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: win.profileNote !== ""
                text: win.profileNote
                color: Theme.primary
                font.pixelSize: 14; font.weight: Font.DemiBold
                verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
            }
        }
    }

    // ---------------------------------------------------------------- vista previa dibujada de cada estilo
    component Mini: Item {
        id: mini
        property string kind: "windows"
        clip: true
        Image {
            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(480, 270)
            asynchronous: true
            source: "file://" + (mini.kind === "ranitax" ? win.frog : win.wallDir + ({ noche: "/thumbs/noche", macos: "/thumbs/glass",
                                                                                   minimal: "/thumbs/minimal", windows: "/thumbs/glass" })[mini.kind] + ".jpg")
        }
        Rectangle { anchors.fill: parent; color: mini.kind === "minimal" ? Qt.rgba(1, 1, 1, 0.35) : "transparent" }
        Rectangle {
            x: parent.width * 0.16; y: parent.height * (mini.kind === "macos" ? 0.2 : 0.14)
            width: parent.width * 0.56; height: parent.height * 0.5; radius: mini.kind === "windows" ? 4 : 9
            color: mini.kind === "minimal" ? Qt.rgba(1, 1, 1, 0.94) : Qt.rgba(0.1, 0.1, 0.13, 0.92)
            border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.12)
            Row {
                anchors.right: mini.kind === "macos" ? undefined : parent.right; anchors.rightMargin: 8
                x: mini.kind === "macos" ? 8 : 0; y: 6; spacing: 5
                Repeater {
                    model: 3
                    Rectangle {
                        required property int index
                        width: mini.kind === "macos" ? 8 : 9; height: mini.kind === "macos" ? 8 : 3; radius: mini.kind === "macos" ? 4 : 1
                        color: mini.kind === "macos" ? [Theme.error, Theme.tertiary, Theme.primary][index] : mini.kind === "minimal" ? Theme.outline : Theme.alpha(Theme.fg, 0.55)
                    }
                }
            }
            Column {
                x: 12; y: 24; spacing: 7
                Repeater {
                    model: 3
                    Rectangle { required property int index; width: [110, 80, 95][index]; height: 6; radius: 3; color: mini.kind === "minimal" ? Theme.outlineVariant : Theme.alpha(Theme.fg, 0.16) }
                }
            }
        }
        Rectangle {   // barra superior
            visible: mini.kind === "ranitax" || mini.kind === "noche" || mini.kind === "macos" || mini.kind === "minimal"
            width: parent.width; height: 14; color: mini.kind === "minimal" ? Qt.rgba(1, 1, 1, 0.8) : Qt.rgba(0.06, 0.06, 0.08, mini.kind === "macos" ? 0.55 : 0.7)
            Rectangle { x: 6; anchors.verticalCenter: parent.verticalCenter; width: 22; height: 6; radius: 3; color: mini.kind === "minimal" ? Theme.outline : Theme.alpha(Theme.fg, 0.5) }
            Rectangle { anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; width: 40; height: 6; radius: 3; color: mini.kind === "minimal" ? Theme.outline : Theme.alpha(Theme.fg, 0.5) }
        }
        Rectangle {   // Windows: barra pegada abajo
            visible: mini.kind === "windows"
            anchors.bottom: parent.bottom; width: parent.width; height: 24; color: Qt.rgba(0.08, 0.08, 0.1, 0.94)
            Row {
                x: 8; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                Rectangle { width: 14; height: 14; radius: 3; color: Theme.primary }
                Rectangle { width: 46; height: 12; radius: 6; color: Theme.alpha(Theme.fg, 0.14) }
                Repeater { model: 4; Rectangle { required property int index; width: 14; height: 14; radius: 3; color: [Theme.tertiary, Theme.brandViolet, Theme.primary, Theme.brandIndigo][index] } }
            }
            Rectangle { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; width: 44; height: 8; radius: 4; color: Theme.alpha(Theme.fg, 0.45) }
        }
        Rectangle {   // Noche y macOS: barra flotante centrada (Minimal: escondida)
            visible: mini.kind === "ranitax" || mini.kind === "noche" || mini.kind === "macos"
            anchors.bottom: parent.bottom; anchors.bottomMargin: 6; anchors.horizontalCenter: parent.horizontalCenter
            width: dockRow.width + 14; height: mini.kind === "macos" ? 28 : 24; radius: 9
            color: Qt.rgba(0.12, 0.1, 0.15, mini.kind === "macos" ? 0.55 : 0.85)
            border.width: 1; border.color: Theme.alpha(Theme.fg, 0.14)
            Row {
                id: dockRow; anchors.centerIn: parent; spacing: 5
                Repeater {
                    model: mini.kind === "macos" ? 6 : 5
                    Rectangle { required property int index; width: mini.kind === "macos" ? 18 : 15; height: width; radius: 4; color: [Theme.primary, Theme.tertiary, Theme.brandViolet, Theme.brandIndigo, Theme.error, Theme.fgMuted][index] }
                }
            }
        }
        Rectangle {   // Minimal: una rayita donde aparece la barra
            visible: mini.kind === "minimal"
            anchors.bottom: parent.bottom; anchors.bottomMargin: 5; anchors.horizontalCenter: parent.horizontalCenter
            width: 60; height: 4; radius: 2; color: Theme.outline
        }
    }

    // ---------------------------------------------------------------- paso 1: estilos
    StepPane {
        idx: 0
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(parent.height * 0.35)
            spacing: 28
            Repeater {
            model: win.options
            Rectangle {
                id: c
                required property var modelData
                required property int index
                readonly property bool on: win.chosen === modelData.id
                readonly property real k: win.stage(1 + index)
                // RanitaxOS: el ancho depende de cuántos estilos hay (son 5) y la altura, del texto,
                // para que en pantallas de 1280 o 1366 px no se corten las tarjetas ni sus descripciones.
                readonly property int n: win.options.length
                width: Math.min(400, (win.width - 160 - 28 * (n - 1)) / n)
                height: Math.max(width * 1.1, info.y + info.implicitHeight + 26); radius: 28
                color: Atomic.on ? "transparent" : (on ? Theme.alpha(Theme.surfaceHighest, 0.94) : area.containsMouse ? Theme.alpha(Theme.surfaceHigh, 0.92) : Theme.alpha(Theme.surfaceContainer, 0.9))
                border.width: on ? 3 : 1
                border.color: on ? Theme.primary : Atomic.on ? Qt.rgba(1, 1, 1, area.containsMouse ? 0.42 : 0.24) : Theme.alpha(Theme.fg, 0.1)
                opacity: k
                scale: area.pressed ? 0.97 : (on ? 1.03 : area.containsMouse ? 1.015 : 1)
                transform: Translate { y: (1 - c.k) * 50 }
                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
                Behavior on color { ColorAnimation { duration: 150 } }
                GlassSheen { radius: c.radius; selected: c.on; hovered: area.containsMouse; activePane: win.step === 0 }
                Mini { x: 18; y: 18; width: parent.width - 36; height: (parent.width - 36) * 0.6; kind: c.modelData.id }
                Column {
                    id: info
                    x: 26; y: (c.width - 36) * 0.6 + 42; width: parent.width - 52; spacing: 10
                    Flow {
                        width: parent.width
                        spacing: 10
                        Txt { text: c.modelData.name; color: Theme.fg; font.pixelSize: Math.max(19, Math.min(28, c.width * 0.1)); font.weight: Font.Bold }
                        Rectangle {
                            visible: c.modelData.tag !== ""
                            width: tagTxt.implicitWidth + 22; height: 28; radius: 14
                            color: c.modelData.tag === "Recomendado" ? Theme.alpha(Theme.primary, 0.2) : Theme.alpha(Theme.fg, 0.08)
                            Txt { id: tagTxt; anchors.centerIn: parent; text: c.modelData.tag; color: c.modelData.tag === "Recomendado" ? Theme.primary : Theme.fgMuted; font.pixelSize: 14; font.weight: Font.DemiBold }
                        }
                    }
                    Txt { width: parent.width; wrapMode: Text.WordWrap; text: c.modelData.desc; color: Theme.fgMuted; font.pixelSize: Math.max(13, Math.min(18, c.width * 0.065)) }
                }
                Rectangle {
                    anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 30
                    width: 40; height: 40; radius: 20; color: Theme.primary
                    scale: c.on ? 1 : 0
                    Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                    Icon { anchors.centerIn: parent; text: "check"; size: 24; color: Theme.primaryFg }
                }
                MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.pick(c.modelData.id) }
            }
        }
        }
    }

    // ---------------------------------------------------------------- paso 2: colores y fondo
    readonly property var walls: [wallDir + "/charca.png", wallDir + "/noche.png", wallDir + "/glass.png",
                                  wallDir + "/minimal.png"]
    readonly property var accents: ["#84B98E", "#7AA2F7", "#14B8A6", "#22C55E", "#E0AF68", "#F7768E", "#6A5CFF"]
    StepPane {
        idx: 1
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(parent.height * 0.33)
            spacing: 30

        // claro / oscuro
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 18
            Repeater {
                model: [{ v: "dark", n: "Oscuro", i: "dark_mode" }, { v: "light", n: "Claro", i: "light_mode" }]
                Rectangle {
                    id: m
                    required property var modelData
                    readonly property bool on: Settings.appearance.mode === modelData.v
                    width: 230; height: 70; radius: 35
                    color: on ? Theme.primary : Atomic.on ? "transparent" : Theme.alpha(Theme.surfaceContainer, 0.9)
                    border.width: 1; border.color: on ? Theme.primary : Atomic.on ? Qt.rgba(1, 1, 1, 0.26) : Theme.alpha(Theme.fg, 0.12)
                    Behavior on color { ColorAnimation { duration: 150 } }
                    GlassSheen { visible: Atomic.on && !m.on; radius: m.radius; selected: false; hovered: mMa.containsMouse; activePane: win.step === 1 }
                    Row {
                        anchors.centerIn: parent; spacing: 10
                        Icon { text: m.modelData.i; size: 24; fill: 1; color: m.on ? Theme.primaryFg : Theme.fg }
                        Txt { anchors.verticalCenter: parent.verticalCenter; text: m.modelData.n; font.pixelSize: 20; font.weight: Font.Bold; color: m.on ? Theme.primaryFg : Theme.fg }
                    }
                    MouseArea { id: mMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { win.lookTouched = true; Settings.set("appearance", "mode", m.modelData.v); } }
                }
            }
        }

        // fondos
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 18
            Repeater {
                model: win.walls
                Rectangle {
                    id: w
                    required property string modelData
                    readonly property bool on: Settings.appearance.wallpaper === modelData
                    width: 260; height: 146; radius: 18
                    color: Atomic.on ? Qt.rgba(1, 1, 1, 0.08) : Theme.surfaceContainer
                    border.width: on ? 3 : 1; border.color: on ? Theme.primary : Atomic.on ? Qt.rgba(1, 1, 1, 0.24) : Theme.alpha(Theme.fg, 0.12)
                    scale: wa.pressed ? 0.95 : on ? 1.04 : 1
                    Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
                    clip: true
                    Image {
                        anchors.fill: parent; anchors.margins: 3
                        visible: w.modelData !== "ranitax:live"
                        fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(520, 292)
                        // miniatura en la carpeta thumbs/ que está junto al fondo
                        // animados: miniatura en thumbs/ junto al fondo; imágenes: la misma imagen, reducida
                        source: !/\.(mp4|webm|mkv|mov|m4v)$/i.test(w.modelData) ? "file://" + w.modelData
                                : "file://" + w.modelData.substring(0, w.modelData.lastIndexOf("/")) + "/thumbs/"
                                  + w.modelData.split("/").pop().replace(/\.[^.]+$/, ".jpg")
                    }
                    Rectangle {
                        visible: Settings.isAnimated(w.modelData)
                        anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 10
                        width: anT.implicitWidth + 36; height: 26; radius: 13; color: Qt.rgba(0, 0, 0, 0.55)
                        Row {
                            anchors.centerIn: parent; spacing: 4
                            Icon { anchors.verticalCenter: parent.verticalCenter; text: "play_circle"; size: 16; fill: 1; color: "white" }
                            Txt { id: anT; anchors.verticalCenter: parent.verticalCenter; text: "Animado"; font.pixelSize: 13; font.weight: Font.Bold; color: "white" }
                        }
                    }
                    Item {
                        anchors.fill: parent
                        visible: w.modelData === "ranitax:live"
                        Rectangle { anchors.fill: parent; anchors.margins: 3; radius: 15; gradient: Gradient { GradientStop { position: 0; color: Theme.surface } GradientStop { position: 1; color: Atomic.on ? Qt.rgba(1, 1, 1, 0.08) : Theme.surfaceContainer } } }
                        Image { anchors.centerIn: parent; width: 70; height: 70; source: Theme.mark; sourceSize: Qt.size(140, 140) }
                        Txt { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 10; text: "Charca viva"; color: "white"; font.pixelSize: 14; font.weight: Font.DemiBold }
                    }
                    MouseArea { id: wa; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { win.lookTouched = true; Settings.set("appearance", "wallpaper", w.modelData); } }
                }
            }
        }

        // colores
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 26
            Rectangle {
                id: dyn
                readonly property bool on: Settings.appearance.dynamicColors
                width: 300; height: 62; radius: 31
                color: Atomic.on ? "transparent" : (on ? Theme.alpha(Theme.primary, 0.2) : Theme.alpha(Theme.surfaceContainer, 0.9))
                border.width: 1; border.color: on ? Theme.primary : Atomic.on ? Qt.rgba(1, 1, 1, 0.26) : Theme.alpha(Theme.fg, 0.12)
                GlassSheen { radius: dyn.radius; selected: dyn.on; hovered: dynMa.containsMouse; activePane: win.step === 1 }
                Row {
                    anchors.centerIn: parent; spacing: 10
                    Icon { text: "palette"; size: 22; fill: 1; color: Theme.fg }
                    Txt { anchors.verticalCenter: parent.verticalCenter; text: "Colores de tu fondo"; font.pixelSize: 18; font.weight: Font.DemiBold; color: Theme.fg }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter; width: 42; height: 24; radius: 12
                        color: dyn.on ? Theme.primary : Theme.alpha(Theme.fg, 0.2)
                        Rectangle { width: 18; height: 18; radius: 9; y: 3; x: dyn.on ? 21 : 3; color: dyn.on ? Theme.primaryFg : Theme.fg; Behavior on x { NumberAnimation { duration: 150 } } }
                    }
                }
                MouseArea { id: dynMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { win.lookTouched = true; Settings.set("appearance", "dynamicColors", !dyn.on); } }
            }
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 12
                opacity: Settings.appearance.dynamicColors ? 0.35 : 1
                Repeater {
                    model: win.accents
                    Rectangle {
                        id: sw
                        required property string modelData
                        readonly property bool on: !Settings.appearance.dynamicColors && Settings.appearance.accent.toLowerCase() === modelData.toLowerCase()
                        width: 44; height: 44; radius: 22; color: modelData
                        border.width: on ? 4 : 0; border.color: "white"
                        scale: on ? 1.12 : 1
                        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: { win.lookTouched = true; Settings.setMany({ appearance: { dynamicColors: false, accent: sw.modelData } }); }
                        }
                    }
                }
            }
        }
        }
    }


    // ---------------------------------------------------------------- paso 3: la forma del shell
    function stepShell(d: int): void {
        const ids = shells.map(x => x.id);
        const i = Math.max(0, ids.indexOf(Settings.ui.shell));
        Serp.choose(ids[Math.max(0, Math.min(ids.length - 1, i + d))], win.lookTouched, true);
    }
    readonly property var shells: [
        { id: "caelestial", name: "Estándar", tag: "Por defecto",
          desc: "Barra superior con menú Ranitax, dock flotante y paneles translúcidos con tus colores." },
        { id: "atomic", name: "Cristal", tag: "Vidrio",
          desc: "Paneles con efecto de refracción de cristal sobre el fondo. Requiere gráfica dedicada o integrada." },
        { id: "serpantium", name: "Compacto", tag: "Alternativo",
          desc: "Barra de píldoras, paneles oscuros desplegables y tipografía monoespaciada." },
    ]
    StepPane {
        idx: 2
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(parent.height * 0.33)
            spacing: 26
            Repeater {
            model: win.shells
            Rectangle {
                id: sc
                required property var modelData
                readonly property bool on: Settings.ui.shell === modelData.id
                readonly property bool serp: modelData.id === "serpantium"
                readonly property bool atomic: modelData.id === "atomic"
                width: Math.min(520, (win.width - 260) / 3); height: width * 0.92; radius: 30
                color: Atomic.on ? "transparent" : (on ? Theme.alpha(Theme.surfaceHighest, 0.94) : sa.containsMouse ? Theme.alpha(Theme.surfaceHigh, 0.92) : Theme.alpha(Theme.surfaceContainer, 0.9))
                border.width: on ? 3 : 1
                border.color: on ? Theme.primary : Atomic.on ? Qt.rgba(1, 1, 1, sa.containsMouse ? 0.42 : 0.24) : Theme.alpha(Theme.fg, 0.1)
                scale: sa.pressed ? 0.97 + 0.04 * fill : on ? 1.02 : 1
                Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                GlassSheen { radius: sc.radius; selected: sc.on; hovered: sa.containsMouse; activePane: win.step === 2 }

                // Serpantium se elige manteniendo presionado (como en Serpantinum): la tarjeta
                // se llena de rosado y, al llenarse, una franja rosada barre la pantalla
                readonly property bool needsHold: serp && !on
                property real fill: 0
                onOnChanged: fill = 0
                onFillChanged: if (fill >= 1 && needsHold && !wipeAnim.running) wipeAnim.start()
                NumberAnimation { id: fillAnim; target: sc; property: "fill" }
                function startHold() {
                    fillAnim.stop(); fillAnim.to = 1; fillAnim.duration = 1300 * (1 - fill);
                    fillAnim.easing.type = Easing.InQuad; fillAnim.start();
                }
                function cancelHold() {
                    if (fill >= 1) return;
                    fillAnim.stop(); fillAnim.to = 0; fillAnim.duration = 380 * fill;
                    fillAnim.easing.type = Easing.OutCubic; fillAnim.start();
                }
                // el relleno: una copia rosada de la tarjeta, recortada de izquierda a derecha
                Item {
                    width: sc.width * sc.fill; height: sc.height
                    clip: true
                    z: 1
                    Rectangle {
                        width: sc.width; height: sc.height; radius: sc.radius
                        color: Theme.alpha(Theme.primary, 0.30)
                    }
                    Rectangle {    // el borde que avanza, más brillante
                        anchors.right: parent.right; width: 3; height: parent.height
                        visible: sc.fill > 0.02 && sc.fill < 0.99
                        color: Theme.primary
                    }
                }

                // vista previa dibujada
                Item {
                    id: pv
                    x: 20; y: 20; width: parent.width - 40; height: width * 0.56
                    clip: true
                    Image {
                        anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(480, 270)
                        source: "file://" + win.wallDir + (sc.atomic ? "/thumbs/glass.jpg" : sc.serp ? "/thumbs/noche.jpg" : "/thumbs/charca.jpg")
                    }
                    // Atomic: paneles translúcidos con reflejo y bisel de cristal estilo Apple
                    Item {
                        anchors.fill: parent; visible: sc.atomic
                        Rectangle {
                            x: 8; y: 6; width: parent.width - 16; height: 16; radius: 8
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.18) }
                                GradientStop { position: 1.0; color: Qt.rgba(0.05, 0.07, 0.12, 0.42) }
                            }
                            border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.42)
                            Rectangle { anchors.top: parent.top; anchors.topMargin: 1; anchors.horizontalCenter: parent.horizontalCenter; width: parent.width - 12; height: 1; color: Qt.rgba(1, 1, 1, 0.55) }
                        }
                        Rectangle {
                            anchors.centerIn: parent; width: parent.width * 0.44; height: parent.height * 0.48; radius: 14
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.20) }
                                GradientStop { position: 0.45; color: Qt.rgba(0.08, 0.10, 0.16, 0.34) }
                                GradientStop { position: 1.0; color: Qt.rgba(0.04, 0.06, 0.10, 0.46) }
                            }
                            border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.44)
                            Rectangle { anchors.top: parent.top; anchors.topMargin: 1; anchors.horizontalCenter: parent.horizontalCenter; width: parent.width - 20; height: 1; color: Qt.rgba(1, 1, 1, 0.62) }
                            Grid { anchors.centerIn: parent; columns: 3; spacing: 8; Repeater { model: 6; Rectangle { width: 16; height: 16; radius: 5; color: Qt.rgba(1, 1, 1, 0.34); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.35) } } }
                        }
                        Rectangle {
                            anchors.bottom: parent.bottom; anchors.bottomMargin: 10; anchors.horizontalCenter: parent.horizontalCenter
                            width: 150; height: 26; radius: 13
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.18) }
                                GradientStop { position: 1.0; color: Qt.rgba(0.05, 0.07, 0.12, 0.42) }
                            }
                            border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.42)
                            Rectangle { anchors.top: parent.top; anchors.topMargin: 1; anchors.horizontalCenter: parent.horizontalCenter; width: parent.width - 18; height: 1; color: Qt.rgba(1, 1, 1, 0.55) }
                        }
                    }
                    // Caelestial: barra arriba, dock flotante, panel de vidrio
                    Item {
                        anchors.fill: parent; visible: !sc.serp && !sc.atomic
                        Rectangle { x: 8; y: 6; width: parent.width - 16; height: 16; radius: 8; color: Qt.rgba(0.08, 0.07, 0.12, 0.75) }
                        Rectangle {
                            anchors.right: parent.right; anchors.rightMargin: 14; y: 30; width: parent.width * 0.3; height: parent.height * 0.55; radius: 12
                            color: Qt.rgba(0.12, 0.1, 0.2, 0.75); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.12)
                            Grid { x: 10; y: 10; columns: 2; spacing: 6; Repeater { model: 4; Rectangle { width: (pv.width * 0.3 - 26) / 2; height: 20; radius: 8; color: index === 0 ? Theme.primary : Qt.rgba(1, 1, 1, 0.12) } } }
                        }
                        Rectangle {
                            anchors.bottom: parent.bottom; anchors.bottomMargin: 10; anchors.horizontalCenter: parent.horizontalCenter
                            width: 170; height: 30; radius: 12; color: Qt.rgba(0.1, 0.09, 0.15, 0.85); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.14)
                            Row { anchors.centerIn: parent; spacing: 6; Repeater { model: 6; Rectangle { width: 18; height: 18; radius: 5; color: [Theme.primary, Theme.brandViolet, Theme.brandIndigo, Theme.primary, Theme.tertiary, Theme.error][index] } } }
                        }
                    }
                    // Compacto: píldoras arriba y un panel oscuro que baja
                    Item {
                        anchors.fill: parent; visible: sc.serp
                        Row {
                            x: 6; y: 6; spacing: 4
                            Repeater { model: [14, 14, 44, 70]; Rectangle { required property var modelData; width: modelData; height: 14; radius: 4; color: Serp.card } }
                        }
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter; y: 6; spacing: 4
                            Rectangle { width: 48; height: 14; radius: 4; color: Serp.card; Txt { anchors.centerIn: parent; text: "23:40"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 8; color: Serp.fg } }
                            Rectangle { width: 30; height: 14; radius: 4; color: Serp.card }
                        }
                        Row {
                            anchors.right: parent.right; anchors.rightMargin: 6; y: 6; spacing: 4
                            Repeater { model: [40, 30, 26, 26, 14]; Rectangle { required property var modelData; required property int index; width: modelData; height: 14; radius: 4; color: index === 4 ? Theme.primary : Serp.card } }
                        }
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter; y: 26; width: parent.width * 0.55; height: parent.height * 0.5; radius: 10
                            color: Serp.bg; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.08)
                            Txt { x: parent.width * 0.38; anchors.verticalCenter: parent.verticalCenter; text: "23:40"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 26; font.bold: true; color: Serp.fg }
                            Grid {
                                x: 10; y: 12; columns: 7; spacing: 3
                                Repeater { model: 28; Rectangle { width: 7; height: 7; radius: 2; color: index === 17 ? Theme.primary : Qt.rgba(1, 1, 1, 0.14) } }
                            }
                            Txt { anchors.right: parent.right; anchors.rightMargin: 10; y: 10; text: "12°"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 18; font.bold: true; color: Serp.fg }
                        }
                    }
                }

                Column {
                    x: 30; y: pv.y + pv.height + 22; width: parent.width - 60; spacing: 10
                    Row {
                        spacing: 12
                        Txt { text: sc.modelData.name; color: Theme.fg; font.pixelSize: 30; font.weight: Font.Bold; font.family: sc.serp ? "JetBrainsMono Nerd Font" : "Inter" }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: st.implicitWidth + 22; height: 28; radius: 14
                            color: sc.serp ? Theme.alpha(Theme.primary, 0.18) : Theme.alpha(Theme.fg, 0.08)
                            Txt { id: st; anchors.centerIn: parent; text: sc.modelData.tag; color: sc.serp ? Theme.primary : Theme.fgMuted; font.pixelSize: 14; font.weight: Font.DemiBold }
                        }
                    }
                    Txt { width: parent.width; wrapMode: Text.WordWrap; text: sc.modelData.desc; color: Theme.fgMuted; font.pixelSize: 16; elide: Text.ElideNone }
                }
                Rectangle {
                    anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 34
                    width: 40; height: 40; radius: 20; color: Theme.primary
                    scale: sc.on ? 1 : 0
                    Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                    Icon { anchors.centerIn: parent; text: "check"; size: 24; color: Theme.primaryFg }
                }
                // aviso sobre la vista previa: «Mantén presionado»
                Rectangle {
                    z: 2
                    visible: sc.needsHold
                    anchors.horizontalCenter: pv.horizontalCenter; y: pv.y + pv.height - height - 14
                    width: holdRow.implicitWidth + 28; height: 38; radius: 19
                    color: sc.fill > 0 ? Theme.primary : Theme.alpha(Theme.surface, 0.88)
                    border.width: 1; border.color: Theme.alpha(Theme.primary, 0.6)
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Row {
                        id: holdRow
                        anchors.centerIn: parent; spacing: 8
                        Icon { anchors.verticalCenter: parent.verticalCenter; text: "touch_app"; size: 18; fill: 1; color: sc.fill > 0 ? Theme.primaryFg : Theme.primary }
                        Txt {
                            anchors.verticalCenter: parent.verticalCenter
                            text: sc.fill > 0 ? "Sigue presionando…" : "Mantén presionado para elegir"
                            font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 14; font.bold: true
                            color: sc.fill > 0 ? Theme.primaryFg : Theme.fg
                        }
                    }
                }
                MouseArea {
                    id: sa
                    z: 3
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onPressed: if (sc.needsHold) sc.startHold()
                    onReleased: sc.cancelHold()
                    onCanceled: sc.cancelHold()
                    onClicked: if (!sc.serp) Serp.choose(sc.modelData.id, win.lookTouched, true)
                }
            }
        }
        }
    }


    // ---------------------------------------------------------------- paso 4: sonidos
    onStepChanged: { if (step !== 3) Sounds.stopPreview(); if (step === 4) { Icons.refresh(); pickedIcons = Icons.current; } }
    StepPane {
        idx: 3
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(parent.height * 0.32)
            spacing: 22
            Grid {
            anchors.horizontalCenter: parent.horizontalCenter
            columns: 4; columnSpacing: 20; rowSpacing: 20
            Repeater {
                model: Sounds.packs
                Rectangle {
                    id: sp
                    required property var modelData
                    readonly property bool on: Settings.sounds.enabled && Settings.sounds.pack === modelData.id
                    readonly property bool playing: Sounds.previewing === modelData.id
                    width: Math.min(330, (win.width - 380) / 4); height: 178; radius: 24
                    color: Atomic.on ? "transparent" : (on ? Theme.alpha(Theme.surfaceHighest, 0.94) : spa.containsMouse ? Theme.alpha(Theme.surfaceHigh, 0.92) : Theme.alpha(Theme.surfaceContainer, 0.9))
                    border.width: on ? 3 : 1
                    border.color: on ? Theme.primary : Atomic.on ? Qt.rgba(1, 1, 1, spa.containsMouse ? 0.42 : 0.24) : Theme.alpha(Theme.fg, 0.1)
                    scale: spa.pressed ? 0.97 : 1
                    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
                    GlassSheen { radius: sp.radius; selected: sp.on; hovered: spa.containsMouse; activePane: win.step === 3 }
                    MouseArea {
                        id: spa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Settings.setMany({ sounds: { enabled: true, pack: sp.modelData.id } });
                            if (!sp.playing) Sounds.preview(sp.modelData.id);
                        }
                    }
                    Rectangle {
                        x: 22; y: 22; width: 48; height: 48; radius: 24
                        color: Theme.alpha(Theme.fg, 0.08)
                        Icon { anchors.centerIn: parent; text: sp.modelData.icon; size: 26; fill: 1; color: Theme.primary }
                    }
                    Txt { x: 22; y: 84; text: sp.modelData.name; color: Theme.fg; font.pixelSize: 21; font.weight: Font.Bold }
                    Txt { x: 22; y: 114; width: parent.width - 44; wrapMode: Text.WordWrap; elide: Text.ElideNone; maximumLineCount: 2
                          text: sp.modelData.desc; color: Theme.fgMuted; font.pixelSize: 14 }
                    // botón grande para escuchar (con barritas que bailan mientras suena)
                    Rectangle {
                        anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 18
                        width: 56; height: 56; radius: 28
                        color: sp.playing ? Theme.primary : pa.containsMouse ? Theme.alpha(Theme.fg, 0.16) : Theme.alpha(Theme.fg, 0.09)
                        scale: pa.pressed ? 0.9 : 1
                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                        Icon { visible: !sp.playing; anchors.centerIn: parent; anchors.horizontalCenterOffset: 2; text: "play_arrow"; size: 30; fill: 1; color: Theme.fg }
                        Row {
                            visible: sp.playing
                            anchors.centerIn: parent; spacing: 4
                            Repeater {
                                model: 4
                                Rectangle {
                                    id: eqb
                                    required property int index
                                    width: 5; radius: 2; anchors.bottom: parent.bottom
                                    color: Theme.primaryFg
                                    property real h: 8
                                    height: h
                                    Behavior on h { NumberAnimation { duration: 140 } }
                                    Timer { running: sp.playing; interval: 150 + eqb.index * 37; repeat: true; triggeredOnStart: true; onTriggered: eqb.h = 6 + Math.random() * 18 }
                                }
                            }
                        }
                        MouseArea {
                            id: pa; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: Sounds.preview(sp.modelData.id)
                        }
                    }
                    Rectangle {
                        anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 18
                        width: 30; height: 30; radius: 15; color: Theme.primary
                        scale: sp.on ? 1 : 0
                        Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutBack } }
                        Icon { anchors.centerIn: parent; text: "check"; size: 19; color: Theme.primaryFg }
                    }
                }
            }
        }
        // sin sonidos
        Rectangle {
            id: offBtn
            anchors.horizontalCenter: parent.horizontalCenter
            width: offRow.implicitWidth + 40; height: 52; radius: 26
            color: Atomic.on ? "transparent" : (!Settings.sounds.enabled ? Theme.alpha(Theme.primary, 0.2) : offMa.containsMouse ? Theme.surfaceHigh : Theme.alpha(Theme.surfaceContainer, 0.9))
            border.width: 1; border.color: !Settings.sounds.enabled ? Theme.primary : Atomic.on ? Qt.rgba(1, 1, 1, 0.26) : Theme.alpha(Theme.fg, 0.12)
            GlassSheen { radius: offBtn.radius; selected: !Settings.sounds.enabled; hovered: offMa.containsMouse; activePane: win.step === 3 }
            Row {
                id: offRow; anchors.centerIn: parent; spacing: 10
                Icon { anchors.verticalCenter: parent.verticalCenter; text: "volume_off"; size: 22; color: Theme.fg }
                Txt { anchors.verticalCenter: parent.verticalCenter; text: Settings.sounds.enabled ? "Prefiero sin sonidos" : "Sin sonidos (puedes activarlos en Personalizar)"; color: Theme.fg; font.pixelSize: 16; font.weight: Font.DemiBold }
            }
            MouseArea { id: offMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { Sounds.stopPreview(); Settings.set("sounds", "enabled", !Settings.sounds.enabled); } }
        }
        }
    }

    // ---------------------------------------------------------------- paso 5: íconos
    // Se aplican al terminar la bienvenida (cambiar los íconos recarga el escritorio un
    // segundo). Los que no vienen instalados se descargan en ese momento.
    property string pickedIcons: Icons.current
    function applyIcons(): void { Icons.choose(pickedIcons); }
    StepPane {
        idx: 4
        Grid {
            id: iconsGrid
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(parent.height * 0.34)
            columns: Math.min(3, Math.max(1, Icons.packs.length))
            columnSpacing: 22; rowSpacing: 22
            Repeater {
            model: Icons.packs
            Rectangle {
                id: ic
                required property var modelData
                readonly property bool on: win.pickedIcons === modelData.id
                width: Math.min(440, (win.width - 320) / Math.min(3, Math.max(2, Icons.packs.length))); height: 230; radius: 24
                color: Atomic.on ? "transparent" : (on ? Theme.alpha(Theme.surfaceHighest, 0.94) : ica.containsMouse ? Theme.alpha(Theme.surfaceHigh, 0.92) : Theme.alpha(Theme.surfaceContainer, 0.9))
                border.width: on ? 3 : 1
                border.color: on ? Theme.primary : Atomic.on ? Qt.rgba(1, 1, 1, ica.containsMouse ? 0.42 : 0.24) : Theme.alpha(Theme.fg, 0.1)
                scale: ica.pressed ? 0.97 : on ? 1.02 : 1
                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
                GlassSheen { radius: ic.radius; selected: ic.on; hovered: ica.containsMouse; activePane: win.step === 4 }
                // muestra: los mismos íconos de cada paquete (imagen preparada al compilar)
                Rectangle {
                    x: 16; y: 16; width: parent.width - 32; height: 120; radius: 16
                    color: Qt.rgba(1, 1, 1, 0.05)
                    Image {
                        anchors.fill: parent; anchors.margins: 12
                        fillMode: Image.PreserveAspectFit
                        source: Icons.preview(ic.modelData.id)
                        sourceSize: Qt.size(820, 200)
                        asynchronous: true
                    }
                }
                Row {
                    x: 22; y: 150; spacing: 10
                    Txt { text: ic.modelData.name; color: Theme.fg; font.pixelSize: 21; font.weight: Font.Bold }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: tagT.implicitWidth + 18; height: 24; radius: 12
                        color: Icons.installed[ic.modelData.id] ? Theme.alpha(Theme.primary, 0.18) : Theme.alpha(Theme.fg, 0.08)
                        Txt { id: tagT; anchors.centerIn: parent; font.pixelSize: 12; font.weight: Font.DemiBold
                              text: Icons.installed[ic.modelData.id] ? "Instalado" : "Se descarga · " + ic.modelData.size
                              color: Icons.installed[ic.modelData.id] ? Theme.primary : Theme.fgMuted }
                    }
                }
                Txt { x: 22; y: 184; width: parent.width - 80; text: ic.modelData.desc; color: Theme.fgMuted; font.pixelSize: 15 }
                Rectangle {
                    anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 18
                    width: 30; height: 30; radius: 15; color: Theme.primary
                    scale: ic.on ? 1 : 0
                    Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutBack } }
                    Icon { anchors.centerIn: parent; text: "check"; size: 19; color: Theme.primaryFg }
                }
                MouseArea { id: ica; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.pickedIcons = ic.modelData.id }
            }
        }
        }
        Txt {
            anchors.horizontalCenter: parent.horizontalCenter
            y: iconsGrid.y + iconsGrid.implicitHeight + 28
            text: "Las carpetas toman el color de tu escritorio. Al terminar, el escritorio se recarga un segundo."
            color: Theme.fgMuted; font.pixelSize: 15
        }
    }

    // ---------------------------------------------------------------- pie (pasos clicables + navegación)
    readonly property var stepLabels: ["Estilo", "Colores", "Escritorio", "Sonidos", "Íconos"]
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom; anchors.bottomMargin: Math.round(parent.height * 0.145)
        spacing: 10
        opacity: win.stage(5)
        Repeater {
            model: win.stepLabels
            Rectangle {
                id: dot
                required property int index
                required property string modelData
                readonly property bool cur: index === win.step
                readonly property bool done: index < win.step
                width: cur ? dotRow.implicitWidth + 24 : 32
                height: 32; radius: 16
                color: cur ? Theme.primary : done ? Theme.alpha(Theme.primary, 0.22) : dotMa.containsMouse ? Theme.alpha(Theme.fg, 0.14) : Theme.alpha(Theme.fg, 0.08)
                border.width: cur ? 0 : 1
                border.color: done ? Theme.alpha(Theme.primary, 0.45) : Theme.alpha(Theme.fg, 0.12)
                Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 180 } }
                Row {
                    id: dotRow
                    anchors.centerIn: parent; spacing: 6
                    Icon {
                        visible: dot.done
                        anchors.verticalCenter: parent.verticalCenter
                        text: "check"; size: 15; color: Theme.primary
                    }
                    Txt {
                        visible: !dot.done
                        anchors.verticalCenter: parent.verticalCenter
                        text: String(dot.index + 1)
                        font.pixelSize: 13; font.weight: Font.Bold
                        color: dot.cur ? Theme.primaryFg : Theme.fgMuted
                        verticalAlignment: Text.AlignVCenter
                    }
                    Txt {
                        visible: dot.cur
                        anchors.verticalCenter: parent.verticalCenter
                        text: dot.modelData
                        font.pixelSize: 13; font.weight: Font.Bold
                        color: Theme.primaryFg
                        verticalAlignment: Text.AlignVCenter
                    }
                }
                MouseArea {
                    id: dotMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: win.goStep(dot.index)
                }
            }
        }
    }
    Row {
        anchors.right: parent.right; anchors.rightMargin: 120
        anchors.bottom: parent.bottom; anchors.bottomMargin: Math.round(parent.height * 0.055)
        spacing: 18
        opacity: win.stage(5)
        Rectangle {
            width: 170; height: 60; radius: 30
            color: Atomic.on ? Qt.rgba(1, 1, 1, backMa.containsMouse ? 0.16 : 0.08) : (backMa.containsMouse ? Theme.alpha(Theme.fg, 0.08) : "transparent")
            border.width: 1; border.color: Atomic.on ? Qt.rgba(1, 1, 1, 0.28) : Theme.alpha(Theme.fg, 0.22)
            scale: backMa.pressed ? 0.93 : 1
            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
            Behavior on color { ColorAnimation { duration: 150 } }
            Txt { anchors.centerIn: parent; text: win.step === 0 ? "Saltar" : "Atrás"; color: Theme.fg; font.pixelSize: 19; font.weight: Font.DemiBold }
            MouseArea { id: backMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sounds.stopPreview(); win.step === 0 ? win.finish() : win.goStep(win.step - 1); } }
        }
        Rectangle {
            id: goBtn
            width: goRow.implicitWidth + 64; height: 60; radius: 30; color: goMa.containsMouse ? Theme.brandViolet : Theme.primary
            scale: goMa.pressed ? 0.93 : goMa.containsMouse ? 1.03 : 1
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: 180 } }
            // onda expansiva al finalizar la bienvenida
            Rectangle {
                anchors.centerIn: parent
                visible: win.finishBurst > 0.01
                width: 60 + win.finishBurst * Math.max(win.width, win.height) * 1.6
                height: width; radius: width / 2
                color: Theme.alpha(Theme.primary, Math.max(0, (1 - win.finishBurst) * 0.35))
            }
            Row {
                id: goRow
                anchors.centerIn: parent; spacing: 8
                Txt { text: win.step < 4 ? "Continuar" : (win.live ? "Empezar a probar RanitaxOS" : "Empezar a usar RanitaxOS"); color: Theme.primaryFg; font.pixelSize: 19; font.weight: Font.Bold }
                Icon { anchors.verticalCenter: parent.verticalCenter; text: win.step < 4 ? "arrow_forward" : "check"; size: 20; color: Theme.primaryFg }
            }
            MouseArea { id: goMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.step < 4 ? win.goStep(win.step + 1) : win.finish() }
        }
    }

    // Al elegir Serpantium: una franja rosada (y una gris detrás) barre la pantalla; justo
    // cuando la cubre entera se cambia el shell, así el cambio no se ve a medias
    property real wipe: 0
    SequentialAnimation {
        id: wipeAnim
        NumberAnimation { target: win; property: "wipe"; from: 0; to: 0.5; duration: 480; easing.type: Easing.InCubic }
        ScriptAction { script: Serp.choose("serpantium", win.lookTouched, true) }
        PauseAnimation { duration: 160 }
        NumberAnimation { target: win; property: "wipe"; from: 0.5; to: 1; duration: 620; easing.type: Easing.OutCubic }
        ScriptAction { script: win.wipe = 0 }
    }
    Item {
        anchors.fill: parent
        visible: win.wipe > 0
        z: 100
        // franja rosada de 1,6 pantallas y una gris de 0,4 detrás: en wipe = 0,5 la rosada
        // tapa todo (de -0,1 a 1,5 del ancho) y en wipe = 1 las dos ya salieron por la derecha
        readonly property real band: win.width * 1.6
        readonly property real trail: win.width * 0.4
        readonly property real x0: -band + win.wipe * (win.width + band + trail)
        Rectangle { x: parent.x0 - parent.trail; width: parent.trail; height: parent.height; color: Atomic.on ? Theme.surface : Theme.surfaceHighest }
        Rectangle { x: parent.x0; width: parent.band; height: parent.height; color: Theme.primary }
        MouseArea { anchors.fill: parent }       // mientras pasa, no se toca nada
    }

    // teclado: flechas para elegir, Enter para seguir, Esc para saltar
    Item {
        focus: win.open
        Keys.onLeftPressed: if (win.step === 2) win.stepShell(-1); else if (win.step === 0) { const i = win.options.findIndex(o => o.id === win.chosen); win.pick(win.options[Math.max(0, i - 1)].id); }
        Keys.onRightPressed: if (win.step === 2) win.stepShell(1); else if (win.step === 0) { const i = win.options.findIndex(o => o.id === win.chosen); win.pick(win.options[Math.min(win.options.length - 1, i + 1)].id); }
        Keys.onReturnPressed: win.step < 4 ? win.goStep(win.step + 1) : win.finish()
        Keys.onEscapePressed: win.finish()
    }
}
