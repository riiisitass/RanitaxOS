import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components
import "cards"

// Pantalla de bloqueo: panel translúcido con hora, avatar/marca RanitaxOS y contraseña al
// centro, más tarjetas configurables a los lados. Sin QtQuick.Shapes; efectos reducidos en VM.
Item {
    id: root

    required property var lock
    property bool preview: false          // vista previa desde Personalizar (no bloquea)
    signal closePreview
    anchors.fill: parent

    // Sin animaciones (Personalizar → Ventanas): todo aparece quieto
    readonly property bool still: Settings.windows.animations === "none"
    readonly property real k: Theme.animMult > 0 ? Theme.animMult : 0.001

    // reloj de animación continuo (solo en hardware real con animaciones activas)
    property real time: 0
    readonly property bool lowPower: Quickshell.env("RANITAX_VIRTUALBOX") === "1"
                                     || Quickshell.env("QT_QUICK_BACKEND") === "software"
                                     || Quickshell.env("LIBGL_ALWAYS_SOFTWARE") === "1"
                                     || Quickshell.env("RANITAX_APPS_GL_SOFTWARE") === "1"
                                     || !!Quickshell.env("RANITAX_SOFTWARE_GL")
    FrameAnimation {
        running: !root.still && !root.lowPower
        onTriggered: root.time += frameTime
    }

    // entrada (0 → 1) y salida al desbloquear (0 → 1)
    property real appear: 0
    NumberAnimation on appear { from: 0; to: 1; duration: 1400 * root.k; easing.type: Easing.Linear }
    property real out: root.lock.leaving ? 1 : 0
    Behavior on out { NumberAnimation { duration: 600 * root.k; easing.type: Easing.InOutCubic } }

    // avance (0..1) de un elemento que entra `delay` ms después y dura `len` ms
    function stage(delay: real, len: real): real {
        return Math.max(0, Math.min(1, (appear * 1400 - delay) / len));
    }
    function back(x: real): real { const c = 1.7; return 1 + (c + 1) * Math.pow(x - 1, 3) + c * Math.pow(x - 1, 2); }
    function ease(x: real): real { return 1 - Math.pow(1 - x, 3); }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }
    readonly property bool h24: Settings.clock.format24h

    // Tarjetas disponibles: clave → componente
    readonly property var cards: ({
        weather: weatherC, fetch: fetchC, media: mediaC, stats: statsC, notifs: notifsC, calendar: calendarC
    })
    Component { id: weatherC; WeatherCard {} }
    Component { id: fetchC; FetchCard {} }
    Component { id: mediaC; MediaCard {} }
    Component { id: statsC; StatsCard {} }
    Component { id: notifsC; NotifsCard {} }
    Component { id: calendarC; CalendarCard {} }

    // ---------------------------------------------------------- fondo vivo
    Item {
        anchors.fill: parent
        opacity: 1 - 0.6 * root.out
        Image {
            anchors.fill: parent
            visible: Settings.appearance.wallpaper !== "ranitax:live"
            source: visible ? Settings.stillUrl(Settings.appearance.wallpaper) : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
            sourceSize: Qt.size(Math.max(480, Math.round(root.width / 2)), Math.max(270, Math.round(root.height / 2)))
            opacity: status === Image.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.anim } }
            scale: root.lowPower ? 1.0 : (1.08 - 0.05 * root.ease(root.appear) + 0.015 * Math.sin(root.time * 0.08))
            layer.enabled: !root.lowPower
            layer.effect: MultiEffect { blurEnabled: true; blur: 0.4 + 0.6 * root.ease(root.stage(0, 700)); blurMax: 48 }
        }
        Loader {
            anchors.fill: parent
            active: Settings.appearance.wallpaper === "ranitax:live"
            sourceComponent: LiveWallpaper {
                running: !root.still && !root.lowPower
                scale: root.lowPower ? 1.0 : (1.08 - 0.05 * root.ease(root.appear))
            }
        }
        Rectangle { anchors.fill: parent; color: Theme.alpha(Theme.scrim, (root.lowPower ? 0.52 : 0.38) * root.stage(0, 700)) }

        // manchas de luz suaves (solo en hardware real; opacidad animada fuera del MultiEffect)
        Repeater {
            model: root.lowPower ? [] : [
                { c: Theme.primary, x: 0.22, y: 0.3, r: 460, s: 0.11 },
                { c: Theme.brandViolet, x: 0.78, y: 0.7, r: 520, s: 0.08 },
                { c: Theme.brandCyan, x: 0.55, y: 0.18, r: 380, s: 0.13 },
            ]
            Item {
                required property var modelData
                required property int index
                width: modelData.r; height: width
                x: root.width * modelData.x - width / 2 + Math.sin(root.time * modelData.s + index * 2) * 70
                y: root.height * modelData.y - height / 2 + Math.cos(root.time * modelData.s * 0.8 + index) * 55
                opacity: 0.20 * root.stage(0, 900)
                Rectangle {
                    anchors.fill: parent; radius: width / 2
                    color: parent.modelData.c
                    layer.enabled: true
                    layer.effect: MultiEffect { blurEnabled: true; blur: 1.0; blurMax: 48 }
                }
            }
        }
    }

    // ------------------------------------------------------------- panel
    Rectangle {
        id: panel
        readonly property bool sides: Settings.lock.left.length + Settings.lock.right.length > 0 && root.width > 1100
        anchors.centerIn: parent
        width: sides ? Math.min(root.width - 120, 1560) : 560
        height: Math.min(root.height - 140, 860)
        radius: 40
        color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.78)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.07)
        // entra creciendo con rebote; al desbloquear se agranda y se desvanece
        scale: (0.9 + 0.1 * root.back(root.stage(0, 650))) * (1 + 0.06 * root.out)
        opacity: root.stage(0, 400) * (1 - root.out)

        // borde luminoso (solo en hardware real; en VM usa el borde sobrio del panel)
        Item {
            visible: !root.lowPower
            anchors.fill: parent
            opacity: 0.55
            layer.enabled: !root.lowPower
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: ringMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }
            Rectangle {
                anchors.centerIn: parent
                width: Math.hypot(parent.width, parent.height); height: width
                rotation: root.time * 18
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.35; color: Theme.brandCyan }
                    GradientStop { position: 0.5; color: Theme.brandIndigo }
                    GradientStop { position: 0.65; color: Theme.brandViolet }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }
        }
        Item {
            id: ringMask
            anchors.fill: parent
            visible: false
            layer.enabled: !root.lowPower
            Rectangle {
                anchors.fill: parent
                radius: panel.radius
                color: "transparent"
                border.width: 2
                border.color: "white"
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 18

            // columnas de tarjetas (izquierda y derecha usan esta plantilla)
            component Side: ColumnLayout {
                id: side
                property var keys: []
                property int dir: -1                 // -1 entra desde la izquierda, 1 desde la derecha
                Layout.preferredWidth: 430
                Layout.minimumWidth: 430
                Layout.maximumWidth: 430
                Layout.fillHeight: true
                spacing: 16
                Repeater {
                    model: side.keys
                    Loader {
                        id: ld
                        required property string modelData
                        required property int index
                        readonly property real e: root.ease(root.stage(220 + index * 120, 650))
                        Layout.fillWidth: true
                        Layout.fillHeight: index === side.keys.length - 1
                        Layout.preferredHeight: item ? item.implicitHeight : 0
                        sourceComponent: root.cards[modelData] ?? null
                        opacity: e * (1 - root.out)
                        transform: Translate { x: side.dir * ((1 - ld.e) * 90 + root.out * 70) }
                    }
                }
            }

            Side {
                visible: panel.sides && Settings.lock.left.length > 0
                keys: Settings.lock.left
                dir: -1
            }

            // centro: hora, foto y contraseña
            Item {
                Layout.fillWidth: true
                Layout.minimumWidth: 520
                Layout.fillHeight: true

                Column {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -10
                    spacing: 0

                    // hora: horas gigantes y minutos al lado; cada dígito rueda al cambiar
                    Row {
                        id: clockRow
                        readonly property real e: root.ease(root.stage(120, 700))
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 18
                        opacity: e
                        transform: Translate { y: (1 - clockRow.e) * -40 }
                        Row {
                            Repeater {
                                model: 2
                                RollDigit {
                                    required property int index
                                    ch: Qt.formatDateTime(clock.date, root.h24 ? "HH" : "hh").charAt(index)
                                    color: Theme.primary
                                    font.family: Theme.font
                                    font.pixelSize: 210
                                    font.weight: Font.Black
                                    font.letterSpacing: -6
                                    font.features: { "tnum": 1 }
                                }
                            }
                        }
                        Column {
                            anchors.top: parent.top
                            anchors.topMargin: 30
                            spacing: 8
                            Row {
                                Repeater {
                                    model: 2
                                    RollDigit {
                                        required property int index
                                        ch: Qt.formatDateTime(clock.date, "mm").charAt(index)
                                        color: Theme.fg
                                        font.family: Theme.font
                                        font.pixelSize: 104
                                        font.weight: Font.Black
                                        font.letterSpacing: -3
                                        font.features: { "tnum": 1 }
                                    }
                                }
                            }
                            Rectangle {
                                visible: !root.h24
                                width: ap.implicitWidth + 22; height: 56; radius: 16
                                color: Theme.surfaceHighest
                                Txt { id: ap; anchors.centerIn: parent; text: clock.date.getHours() < 12 ? "AM" : "PM"; font.pixelSize: 34; font.weight: Font.Black; color: Theme.fg }
                            }
                        }
                    }
                    Txt {
                        readonly property real e: root.ease(root.stage(260, 600))
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: clock.date.toLocaleDateString(Theme.locale, "dddd • d MMM").toUpperCase()
                        font.pixelSize: 22; font.weight: Font.Bold
                        font.letterSpacing: 1 + 8 * (1 - e)
                        color: Theme.fg
                        opacity: e
                    }

                    // música en una cápsula de vidrio bajo la fecha (si la tarjeta «Música» no está a los costados)
                    Item { width: 1; height: musicPill.visible ? 18 : 0 }
                    LockMusicPill {
                        id: musicPill
                        readonly property real e: root.ease(root.stage(320, 600))
                        anchors.horizontalCenter: parent.horizontalCenter
                        lowPower: root.lowPower
                        visible: !!musicPill.player && !(panel.sides && Settings.lock.left.concat(Settings.lock.right).indexOf("media") >= 0)
                        opacity: e
                        transform: Translate { y: (1 - musicPill.e) * 12 }
                    }

                    Item { width: 1; height: 36 }

                    // medallón de usuario / marca RanitaxOS (sin QtQuick.Shapes, coherente con Plymouth y SDDM)
                    Item {
                        id: avatarBox
                        readonly property real e: root.stage(380, 800)
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 220; height: 220
                        scale: root.back(e) * (1 - 0.15 * root.out)
                        opacity: Math.min(1, e * 2)

                        // halo sutil de estado (opacidad animada fuera del efecto)
                        Item {
                            anchors.centerIn: parent
                            width: 244; height: 244
                            opacity: root.lowPower ? 0.22 : (0.26 + 0.08 * Math.sin(root.time * 1.6))
                            Rectangle {
                                anchors.fill: parent; radius: width / 2
                                color: root.lock.error ? Theme.error : Theme.primary
                                Behavior on color { ColorAnimation { duration: 300 } }
                                layer.enabled: !root.lowPower
                                layer.effect: MultiEffect { blurEnabled: true; blur: 1.0; blurMax: 48 }
                            }
                        }

                        // aro exterior limpio
                        Rectangle {
                            id: avatar
                            anchors.centerIn: parent
                            width: 204; height: 204; radius: 102
                            color: Theme.surfaceHigh
                            border.width: 3
                            border.color: root.lock.error ? Theme.error : root.lock.success ? Theme.primary : Theme.alpha(Theme.primary, 0.7)
                            Behavior on border.color { ColorAnimation { duration: 240 } }
                            clip: true
                            layer.enabled: !root.lowPower
                            layer.effect: RoundClip { radius: 102 }

                            readonly property string home: Quickshell.env("HOME") ?? ""
                            readonly property var sources: ["file://" + home + "/.face", "file:///var/lib/AccountsService/icons/" + (Quickshell.env("USER") ?? "")]
                            property int si: 0

                            Image {
                                id: face
                                visible: avatar.si < avatar.sources.length && status === Image.Ready
                                anchors.fill: parent
                                anchors.margins: 3
                                sourceSize: Qt.size(256, 256)
                                fillMode: Image.PreserveAspectCrop
                                cache: false
                                Component.onCompleted: source = avatar.sources[0]
                                onStatusChanged: if (status === Image.Error) {
                                    avatar.si++;
                                    if (avatar.si < avatar.sources.length) source = avatar.sources[avatar.si];
                                }
                            }
                            Image {
                                visible: !face.visible
                                anchors.centerIn: parent
                                width: 136; height: 136
                                source: Theme.mark
                                sourceSize: Qt.size(256, 256)
                                fillMode: Image.PreserveAspectFit
                                cache: false
                                rotation: root.lowPower ? 0 : Math.sin(root.time * 0.6) * 4
                            }
                        }
                        // al entrar: check sobre el medallón
                        Rectangle {
                            anchors.centerIn: parent
                            width: 74; height: 74; radius: 37
                            color: Theme.primary
                            scale: root.lock.success ? 1 : 0
                            Behavior on scale { NumberAnimation { duration: 320 * root.k; easing.type: Easing.OutBack } }
                            Icon { anchors.centerIn: parent; text: "check"; size: 44; color: Theme.primaryFg }
                        }
                    }

                    Item { width: 1; height: 28 }

                    // contraseña
                    Item {
                        id: fieldBox
                        readonly property real e: root.ease(root.stage(520, 650))
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 340; height: 54
                        opacity: e
                        transform: Translate { y: (1 - fieldBox.e) * 30 }

                        Rectangle {
                            id: field
                            width: parent.width; height: parent.height
                            radius: 27
                            color: Theme.surfaceHigh
                            border.width: input.activeFocus || root.lock.error ? 2 : 1
                            border.color: root.lock.error ? Theme.error : input.activeFocus ? Theme.alpha(Theme.primary, 0.7) : Qt.rgba(1, 1, 1, 0.1)
                            Behavior on border.color { ColorAnimation { duration: 200 } }

                            Icon {
                                x: 20; anchors.verticalCenter: parent.verticalCenter
                                text: root.lock.success ? "lock_open" : "lock"
                                size: 20; color: root.lock.success ? Theme.success : Theme.fgMuted
                            }
                            TextInput {
                                id: input
                                anchors.fill: parent
                                anchors.leftMargin: 54
                                anchors.rightMargin: 56
                                verticalAlignment: TextInput.AlignVCenter
                                echoMode: TextInput.Password
                                color: "transparent"           // se ven los puntos animados
                                selectionColor: "transparent"
                                selectedTextColor: "transparent"
                                cursorDelegate: Item {}
                                font.pixelSize: Theme.textLarge
                                focus: true
                                enabled: !root.lock.busy && !root.lock.leaving
                                text: root.lock.password
                                onTextChanged: root.lock.password = text
                                onAccepted: root.preview ? root.closePreview() : root.lock.tryUnlock()
                                Keys.onEscapePressed: if (root.preview) root.closePreview()
                                // la tecla que despierta el campo dormido no se escribe
                                Keys.onPressed: e => { if (!root.preview && root.lock.wake()) e.accepted = true; }
                                Component.onCompleted: forceActiveFocus()
                                TapHandler { onTapped: { root.lock.wake(); input.forceActiveFocus(); } }
                                Txt {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: !input.text
                                    text: root.lock.busy ? "Verificando…" : (root.lock.asleep && !root.preview) ? "Presiona una tecla para escribir" : "Escribe tu contraseña"
                                    color: Theme.fgMuted
                                    font.pixelSize: Theme.textNormal + 1
                                }
                            }
                            // puntos que aparecen con rebote; al verificar hacen una ola
                            Row {
                                x: 54; anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 54 - 56
                                height: 24
                                clip: true
                                spacing: 7
                                Repeater {
                                    model: input.text.length
                                    Rectangle {
                                        id: dot
                                        required property int index
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 11; height: 11; radius: 5.5
                                        color: root.lock.success ? Theme.success : Theme.primary
                                        scale: 0
                                        NumberAnimation on scale { to: 1; duration: 260 * root.k; easing.type: Easing.OutBack; easing.overshoot: 2.5 }
                                        transform: Translate { y: root.lock.busy ? -5 * Math.max(0, Math.sin(root.time * 9 - dot.index * 0.6)) : 0 }
                                    }
                                }
                            }
                            Rectangle {
                                anchors.right: parent.right
                                anchors.rightMargin: 7
                                anchors.verticalCenter: parent.verticalCenter
                                width: 40; height: 40; radius: 20
                                color: input.text ? Theme.primary : "transparent"
                                Behavior on color { ColorAnimation { duration: 180 } }
                                scale: input.text ? 1 : 0.85
                                Behavior on scale { NumberAnimation { duration: 220 * root.k; easing.type: Easing.OutBack } }
                                Icon {
                                    anchors.centerIn: parent
                                    text: root.lock.busy ? "progress_activity" : "arrow_forward"
                                    color: input.text ? Theme.primaryFg : Theme.fg
                                    rotation: root.lock.busy ? root.time * 360 : 0
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.preview ? root.closePreview() : root.lock.tryUnlock() }
                            }
                        }
                        // sacudida al fallar
                        SequentialAnimation {
                            id: shake
                            NumberAnimation { target: field; property: "x"; to: 16; duration: 45 }
                            NumberAnimation { target: field; property: "x"; to: -14; duration: 70 }
                            NumberAnimation { target: field; property: "x"; to: 9; duration: 60 }
                            NumberAnimation { target: field; property: "x"; to: -5; duration: 50 }
                            NumberAnimation { target: field; property: "x"; to: 0; duration: 45 }
                        }
                        Connections {
                            target: root.lock
                            function onErrorChanged() { if (root.lock.error) shake.start(); }
                        }
                    }
                    Item { width: 1; height: 14 }
                    Txt {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.lock.success ? "¡Hola de nuevo!" : root.lock.error || (Quickshell.env("USER") ?? "")
                        color: root.lock.success ? Theme.success : root.lock.error ? Theme.error : Theme.fgMuted
                        font.weight: Font.DemiBold
                        opacity: root.ease(root.stage(620, 600))
                    }
                }
            }

            Side {
                visible: panel.sides && Settings.lock.right.length > 0
                keys: Settings.lock.right
                dir: 1
            }
        }
    }

    // marca abajo
    Row {
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottomMargin: 22
        spacing: 8
        opacity: 0.7 * root.ease(root.stage(900, 500)) * (1 - root.out)
        Image { width: 20; height: 20; source: Theme.mark; sourceSize: Qt.size(40, 40) }
        Txt { text: "RanitaxOS"; color: "white" }
    }
}
