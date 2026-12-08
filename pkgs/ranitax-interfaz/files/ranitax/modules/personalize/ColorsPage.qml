import QtQuick
import QtQuick.Layouts
import QtQuick.Dialogs
import Quickshell
import Quickshell.Io
import qs.services
import qs.components

// Colores y fondo: claro/oscuro, color de acento, fondo de pantalla y efectos.
ColumnLayout {
    id: page

    spacing: 16
    property var walls: []
    property int omittedCount: 0
    readonly property var wallDirs: Settings.appearance.wallpaperDirs ?? []
    readonly property bool workshopOn: Settings.appearance.workshopEnabled ?? true
    // paletas de acento curadas, con nombre (Jade Ranita = la identidad de RanitaxOS, va primera)
    readonly property var accents: [
        { c: "#84B98E", n: "Jade Ranita" }, { c: "#4FD8FF", n: "Charca" }, { c: "#22C58B", n: "Menta" },
        { c: "#FFB547", n: "Ámbar" }, { c: "#FF8A3D", n: "Mandarina" }, { c: "#FF4F7B", n: "Coral" },
        { c: "#B14DFF", n: "Lila" }, { c: "#6A5CFF", n: "Índigo" }
    ]
    readonly property string accentNow: Settings.appearance.dynamicColors ? "" : String(Settings.appearance.accent).toUpperCase()
    readonly property bool customAccent: accentNow !== "" && accents.map(a => a.c.toUpperCase()).indexOf(accentNow) < 0

    function reloadWalls(): void {
        lister.command = Settings.wallIndexCommand();
        lister.running = true;
    }

    onWallDirsChanged: reloadWalls()
    onWorkshopOnChanged: reloadWalls()
    Component.onCompleted: reloadWalls()

    Process {
        id: lister
        property string buf: ""
        stdout: StdioCollector { onStreamFinished: lister.buf = text }
        onExited: (code) => {
            if (code === 0) {
                const parsed = Settings.parseWallIndex(buf);
                page.walls = parsed.items;
                page.omittedCount = parsed.omitted;
            } else {
                fallbackLister.running = true;
            }
        }
    }
    Process {
        id: fallbackLister
        command: ["bash", "-c", Settings.wallListScript, "bash"].concat(Settings.appearance.customWallpapers ?? []).concat(page.wallDirs).concat([
            Quickshell.env("RANITAX_WALLPAPERS") || "/usr/share/backgrounds/ranitax",
            (Quickshell.env("RANITAX_WALLPAPERS") || "/usr/share/backgrounds/ranitax") + "/animados",
            Quickshell.env("HOME") + "/Imágenes/Fondos", Quickshell.env("HOME") + "/Pictures/Wallpapers"
        ])
        stdout: StdioCollector {
            onStreamFinished: {
                const sysDir = Quickshell.env("RANITAX_WALLPAPERS") || "/usr/share/backgrounds/ranitax";
                page.walls = text.trim().split("\n").filter(s => s.length).map(p => ({
                    origin: p.indexOf(sysDir + "/") === 0 ? "sistema" : "propio", path: p, preview: "", title: p.substring(p.lastIndexOf("/") + 1),
                    kind: Settings.isAnimated(p) ? "video" : "imagen"
                }));
                page.omittedCount = 0;
            }
        }
    }

    // Dos pestañas: «Sistema» (fondos oficiales de RanitaxOS y la escena viva) y «Mis fondos» (descargados,
    // elegidos, de tus carpetas o de Steam Workshop), cada una con su carrusel.
    property string wallTab: "sistema"          // sistema | mine
    readonly property var systemWalls: [{ origin: "vivo", path: "ranitax:live", preview: "", title: "Charca viva", kind: "vivo" }]
        .concat(page.walls.filter(w => w.origin === "sistema"))
    readonly property var myWalls: page.walls.filter(w => w.origin !== "sistema")
    readonly property var carouselWalls: wallTab === "mine" ? myWalls : systemWalls
    property int carouselIdx: 0
    readonly property var focusedWall: carouselWalls.length > 0 ? carouselWalls[Math.max(0, Math.min(carouselIdx, carouselWalls.length - 1))] : null

    function syncCarouselToCurrent(): void {
        const cur = Settings.appearance.wallpaper;
        for (let i = 0; i < carouselWalls.length; i++) {
            if (carouselWalls[i].path === cur) {
                carouselIdx = i;
                return;
            }
        }
        carouselIdx = 0;
    }

    // la primera vez se abre la pestaña donde está el fondo actual
    property bool _tabPicked: false
    onWallsChanged: {
        if (!_tabPicked && walls.length) {
            _tabPicked = true;
            if (myWalls.some(w => w.path === Settings.appearance.wallpaper)) wallTab = "mine";
        }
        syncCarouselToCurrent();
    }
    onWallTabChanged: syncCarouselToCurrent()

    // Se guarda desde el shell (al instante) y ranitax-tema recalcula los colores de forma asíncrona.
    function setWallpaper(path: string): void {
        Settings.set("appearance", "wallpaper", path);
        Shell.peekWallpaper();
    }

    // ------------------------------------------------------------- modo
    Group {
        title: "Modo"
        help: "El color general de las ventanas, menús y paneles."
        icon: "contrast"
        RowLayout {
            Layout.fillWidth: true
            spacing: 14
            Repeater {
                model: [{ m: "dark", t: "Oscuro", h: "Descansa la vista de noche" }, { m: "light", t: "Claro", h: "Ideal con mucha luz" }]
                ChoiceCard {
                    id: mc
                    required property var modelData
                    title: modelData.t
                    help: modelData.h
                    selected: Settings.appearance.mode === modelData.m
                    previewHeight: 100
                    onClicked: Settings.set("appearance", "mode", modelData.m)
                    MiniDesktop {
                        anchors.fill: parent
                        v: { const s = Settings.visualState(); s.appearance.mode = mc.modelData.m; return s; }
                    }
                }
            }
        }
    }

    // --------------------------------------------------------- acento
    Group {
        title: "Color de acento"
        help: "Se usa en botones, selecciones e indicadores de todo el sistema."
        icon: "palette"

        Flow {
            Layout.fillWidth: true
            spacing: 12

            // colores del fondo de pantalla
            Rectangle {
                id: dyn
                readonly property bool on: Settings.appearance.dynamicColors
                width: dynRow.implicitWidth + 28
                height: 44
                radius: 22
                color: on ? Theme.primaryContainer : dynArea.containsMouse ? Theme.surfaceHighest : Theme.surfaceHigh
                border.width: on ? 0 : 1
                border.color: Theme.alpha(Theme.fg, 0.1)
                Row {
                    id: dynRow
                    anchors.centerIn: parent
                    spacing: 8
                    Icon { anchors.verticalCenter: parent.verticalCenter; text: "wallpaper"; size: 18; fill: 1; color: dyn.on ? Theme.primaryContainerFg : Theme.primary }
                    Txt { anchors.verticalCenter: parent.verticalCenter; text: "Del fondo de pantalla"; font.weight: Font.DemiBold; color: dyn.on ? Theme.primaryContainerFg : Theme.fg }
                }
                MouseArea {
                    id: dynArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Settings.set("appearance", "dynamicColors", true)
                }
            }

            Repeater {
                model: page.accents
                Rectangle {
                    id: dot
                    required property var modelData
                    readonly property bool on: page.accentNow === modelData.c.toUpperCase()
                    width: 44; height: 44; radius: 22
                    color: "transparent"
                    border.width: on ? 3 : 0
                    border.color: Theme.fg
                    Rectangle {
                        anchors.centerIn: parent
                        width: dot.on ? 32 : dotArea.containsMouse ? 38 : 36
                        height: width
                        radius: width / 2
                        color: dot.modelData.c
                        Behavior on width { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutBack } }
                        Icon { anchors.centerIn: parent; visible: dot.on; text: "check"; size: 18; color: "white" }
                    }
                    MouseArea {
                        id: dotArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Settings.setMany({ appearance: { dynamicColors: false, accent: dot.modelData.c } })
                    }
                    // nombre curado al pasar el mouse
                    Rectangle {
                        visible: dotArea.containsMouse
                        z: 100
                        anchors.bottom: parent.top; anchors.bottomMargin: 6
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: nameTxt.implicitWidth + 20; height: 28; radius: 8
                        color: Theme.surfaceHighest
                        border.width: 1; border.color: Theme.alpha(Theme.fg, 0.1)
                        Txt { id: nameTxt; anchors.centerIn: parent; text: dot.modelData.n; font.pixelSize: Theme.textSmall; font.weight: Font.DemiBold }
                    }
                }
            }

            // color a mano (hex)
            Rectangle {
                width: hexRow.implicitWidth + 24
                height: 44
                radius: 22
                color: Theme.surfaceHigh
                border.width: hexIn.activeFocus || page.customAccent ? 2 : 1
                border.color: hexIn.activeFocus || page.customAccent ? Theme.primary : Theme.alpha(Theme.fg, 0.1)
                Row {
                    id: hexRow
                    anchors.centerIn: parent
                    spacing: 8
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 22; height: 22; radius: 11
                        color: /^#[0-9a-fA-F]{6}$/.test(hexIn.text) ? hexIn.text : Theme.surfaceHighest
                        border.width: 1; border.color: Theme.alpha(Theme.fg, 0.2)
                    }
                    TextInput {
                        id: hexIn
                        anchors.verticalCenter: parent.verticalCenter
                        width: 90
                        text: page.customAccent ? page.accentNow : ""
                        font.family: Theme.font
                        font.pixelSize: Theme.textNormal
                        color: Theme.fg
                        maximumLength: 7
                        validator: RegularExpressionValidator { regularExpression: /#?[0-9a-fA-F]{0,6}/ }
                        function applyHex(): void {
                            const t = text.startsWith("#") ? text : "#" + text;
                            if (/^#[0-9a-fA-F]{6}$/.test(t))
                                Settings.setMany({ appearance: { dynamicColors: false, accent: t.toUpperCase() } });
                        }
                        onAccepted: applyHex()
                        onEditingFinished: applyHex()
                        Txt { visible: !hexIn.text && !hexIn.activeFocus; text: "#Otro color"; color: Theme.fgMuted }
                    }
                }
            }
        }

        // ¿está matugen? (el pipeline acento→tema lo usa; si no, ranitax-tema cae a su método propio)
        Process {
            id: matugenCheck
            property bool ok: true
            running: true
            command: ["sh", "-c", "command -v matugen >/dev/null 2>&1"]
            onExited: (code) => ok = (code === 0)
        }
        // vista previa del acento tomado del fondo + aviso claro si falta matugen
        RowLayout {
            Layout.fillWidth: true
            visible: Settings.appearance.dynamicColors
            spacing: 10
            Rectangle {
                implicitWidth: 28; implicitHeight: 28; radius: 14
                color: Theme.primary
                border.width: 1; border.color: Theme.alpha(Theme.fg, 0.2)
            }
            Txt {
                Layout.fillWidth: true
                text: matugenCheck.ok
                    ? "Acento tomado de tu fondo de pantalla. Cambia el fondo para cambiar el color."
                    : "matugen no está instalado: mientras tanto RanitaxOS deriva el acento del fondo con su propio método."
                color: Theme.fgMuted
                font.pixelSize: Theme.textSmall
                wrapMode: Text.WordWrap
            }
        }
    }

    // ---------------------------------------------------------- tema en apps externas
    Group {
        title: "Apariencia de las apps"
        help: "Lleva los colores de RanitaxOS a las aplicaciones GTK y Qt, Flatpaks incluidos. Los cambios se ven al abrir cada app de nuevo."
        icon: "palette"

        OptionRow {
            title: "Aplicar el tema a apps GTK y Qt"
            help: "Firefox, GNOME, LibreOffice, KDE y demás toman tu paleta. Si lo apagas, vuelven a su aspecto de fábrica."
            icon: "format_color_fill"
            Toggle {
                checked: Settings.appearance.themeApps
                onToggled: v => Settings.set("appearance", "themeApps", v)
            }
        }

        OptionRow {
            title: "Forzar modo oscuro en las apps"
            help: "Las apps usan su variante oscura aunque RanitaxOS esté en claro. Útil para leer de noche sin cambiar todo el escritorio."
            icon: "dark_mode"
            enabled: Settings.appearance.themeApps
            opacity: enabled ? 1 : 0.5
            Toggle {
                checked: Settings.appearance.forceDarkApps
                enabled: Settings.appearance.themeApps
                onToggled: v => Settings.set("appearance", "forceDarkApps", v)
            }
        }
    }

    // ---------------------------------------------------------- toques de identidad de RanitaxOS
    Group {
        title: "Firma RanitaxOS"
        help: "Detalles con personalidad propia. Cada uno se apaga aquí y, apagado, no gasta nada."
        icon: "auto_awesome"

        OptionRow {
            title: "Salto de nenúfar"
            help: "Al abrir el Menú Inicio, una onda de charca brota desde la barra, como una ranita saltando sobre el agua."
            icon: "water_drop"
            Toggle {
                checked: Settings.appearance.lilyRipple
                onToggled: v => Settings.set("appearance", "lilyRipple", v)
            }
        }

        OptionRow {
            title: "Hora dorada"
            help: Settings.display.nightMode === "sunset"
                ? "Al atardecer (18:00–20:00) el fondo vira a tonos cálidos y dorados."
                : "Al atardecer el fondo vira a tonos cálidos. Requiere la luz nocturna en modo «Al atardecer» (Pantalla)."
            icon: "wb_twilight"
            Toggle {
                checked: Settings.appearance.goldenHour
                onToggled: v => Settings.set("appearance", "goldenHour", v)
            }
        }
    }

    // ---------------------------------------------------------- fondos (carrusel horizontal)
    Group {
        title: "Fondo de pantalla"
        help: "Desliza o usa las flechas para explorar tus fondos. Al aplicarlo, la paleta se actualiza sin congelar la interfaz."
        icon: "wallpaper"

        Segmented {
            options: [{ v: "sistema", t: "Sistema", i: "verified" },
                      { v: "mine", t: "Mis fondos" + (page.myWalls.length ? " (" + page.myWalls.length + ")" : ""), i: "photo_library" }]
            value: page.wallTab
            onPicked: v => page.wallTab = v
        }

        // Indicadores de paginación arriba del carrusel
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Item { Layout.fillWidth: true }
            Row {
                spacing: 6
                visible: page.carouselWalls.length > 1 && page.carouselWalls.length <= 18
                Repeater {
                    model: page.carouselWalls.length
                    Rectangle {
                        id: pgDot
                        required property int index
                        readonly property bool active: index === wallCarousel.currentIndex
                        width: active ? 22 : 8
                        height: 8
                        radius: 4
                        color: active ? Theme.primary : Theme.surfaceHighest
                        Behavior on width { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: Theme.animFast } }
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -4
                            cursorShape: Qt.PointingHandCursor
                            onClicked: wallCarousel.currentIndex = pgDot.index
                        }
                    }
                }
            }
            Txt {
                visible: page.carouselWalls.length > 18
                text: (wallCarousel.currentIndex + 1) + " / " + page.carouselWalls.length
                color: Theme.fgMuted
                font.pixelSize: Theme.textSmall
                font.weight: Font.DemiBold
            }
            Item { Layout.fillWidth: true }
        }

        // Carrusel horizontal centrado con tarjeta central destacada
        Item {
            Layout.fillWidth: true
            implicitHeight: 224

            Txt {
                anchors.centerIn: parent
                width: Math.min(parent.width - 48, 460)
                visible: page.carouselWalls.length === 0
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                wrapMode: Text.WordWrap
                maximumLineCount: 3
                elide: Text.ElideRight
                color: Theme.fgMuted
                text: "Aún no tienes fondos propios. Usa «Elegir imagen o video…», «Añadir carpeta…» o descárgalos con Super + W."
            }

            ListView {
                id: wallCarousel
                anchors.fill: parent
                orientation: ListView.Horizontal
                clip: true
                spacing: 12
                model: page.carouselWalls
                currentIndex: page.carouselIdx
                onCurrentIndexChanged: if (currentIndex >= 0) page.carouselIdx = currentIndex
                snapMode: ListView.SnapToItem
                highlightRangeMode: ListView.StrictlyEnforceRange
                preferredHighlightBegin: Math.max(0, (width - 336) / 2)
                preferredHighlightEnd: preferredHighlightBegin + 336
                highlightMoveDuration: Theme.anim

                // un paso por «muesca» de la rueda; el touchpad manda muchos eventos chicos y se acumulan
                // (antes cada evento saltaba un fondo y el carrusel se pasaba de largo)
                WheelHandler {
                    property real acc: 0
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: (ev) => {
                        acc += Math.abs(ev.angleDelta.x) > Math.abs(ev.angleDelta.y) ? ev.angleDelta.x : ev.angleDelta.y;
                        if (Math.abs(acc) < 120) return;
                        const step = acc < 0 ? 1 : -1;
                        acc = 0;
                        wallCarousel.currentIndex = Math.max(0, Math.min(page.carouselWalls.length - 1, wallCarousel.currentIndex + step));
                    }
                }

                Keys.onLeftPressed: currentIndex = Math.max(0, currentIndex - 1)
                Keys.onRightPressed: currentIndex = Math.min(count - 1, currentIndex + 1)
                Keys.onReturnPressed: if (page.focusedWall) page.setWallpaper(page.focusedWall.path)

                delegate: Item {
                    id: slot
                    required property var modelData
                    required property int index
                    readonly property bool isCurrent: ListView.isCurrentItem
                    readonly property bool isLive: modelData.path === "ranitax:live"
                    readonly property bool isApplied: modelData.path === Settings.appearance.wallpaper
                    readonly property string previewUrl: isLive ? "" : Settings.wallPreviewUrl(modelData)
                    readonly property bool gifPreview: !isLive && Settings.isGifPath(modelData.preview || "")
                    width: 336
                    height: 212
                    anchors.verticalCenter: parent ? parent.verticalCenter : undefined

                    Rectangle {
                        id: card
                        anchors.centerIn: parent
                        width: 320
                        height: 184
                        scale: slot.isCurrent ? 1.0 : 0.86
                        opacity: slot.isCurrent ? 1.0 : 0.64
                        radius: Theme.radiusLarge
                        color: Theme.surface
                        border.width: slot.isApplied || slot.isCurrent ? 3 : 1
                        border.color: slot.isApplied || slot.isCurrent ? Theme.primary : Theme.alpha(Theme.fg, 0.12)
                        clip: true
                        layer.enabled: Theme.clipLayers
                        layer.effect: RoundClip { radius: Theme.radiusLarge }

                        Behavior on scale { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic } }
                        Behavior on opacity { NumberAnimation { duration: Theme.animFast } }

                        Loader {
                            anchors.fill: parent
                            anchors.margins: 3
                            active: slot.isLive
                            visible: active
                            sourceComponent: LiveWallpaper {
                                running: slot.isLive && (slot.isCurrent || slot.isApplied)
                            }
                        }

                        Image {
                            id: thumbImg
                            visible: !slot.isLive
                            anchors.fill: parent
                            anchors.margins: slot.isApplied || slot.isCurrent ? 3 : 0
                            source: slot.previewUrl
                            sourceSize: Qt.size(480, 270)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: false
                            onStatusChanged: if (status === Image.Error && !slot.isLive) source = Settings.wallThumbFallback(slot.modelData.path)
                        }

                        Loader {
                            anchors.fill: parent
                            anchors.margins: 3
                            active: slot.gifPreview && slot.isCurrent
                            sourceComponent: AnimatedImage {
                                source: slot.previewUrl
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: false
                                playing: true
                            }
                        }

                        // Etiqueta de tipo (Charca viva / Animado / Workshop)
                        Rectangle {
                            visible: slot.isLive || slot.modelData.kind === "video" || Settings.isAnimated(slot.modelData.path)
                            anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 12
                            width: badgeRow.implicitWidth + 16; height: 24; radius: 12
                            color: Theme.alpha(Theme.surface, 0.78)
                            Row {
                                id: badgeRow
                                anchors.centerIn: parent
                                spacing: 4
                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: slot.isLive ? "water_drop" : "play_circle"
                                    size: 14; fill: 1; color: Theme.primary
                                }
                                Txt {
                                    visible: slot.isLive
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Charca viva"
                                    font.pixelSize: Theme.textSmall; font.weight: Font.Bold; color: Theme.fg
                                }
                                Txt {
                                    visible: !slot.isLive
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: slot.modelData.origin === "workshop" ? "Workshop" : "Animado"
                                    font.pixelSize: Theme.textSmall; font.weight: Font.Bold; color: Theme.fg
                                    width: Math.min(implicitWidth, 120)
                                }
                            }
                        }

                        // Marca de fondo activo
                        Rectangle {
                            visible: slot.isApplied
                            anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 12
                            width: 28; height: 28; radius: 14
                            color: Theme.primary
                            Icon { anchors.centerIn: parent; text: "check"; size: 18; color: Theme.primaryFg }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                wallCarousel.forceActiveFocus();
                                if (slot.isCurrent)
                                    page.setWallpaper(slot.modelData.path);
                                else
                                    wallCarousel.currentIndex = slot.index;
                            }
                        }
                    }
                }
            }

            // Flechas izquierda / derecha para navegar cómodamente
            Rectangle {
                visible: wallCarousel.currentIndex > 0
                anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                width: 40; height: 40; radius: 20
                color: prevArea.containsMouse ? Theme.surfaceHighest : (Atomic.on ? Theme.alpha(Theme.surface, 0.78) : Theme.alpha(Theme.surfaceContainer, 0.92))
                border.width: 1; border.color: Theme.alpha(Theme.fg, 0.14)
                Icon { anchors.centerIn: parent; text: "chevron_left"; size: 22; color: Theme.fg }
                MouseArea {
                    id: prevArea
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: wallCarousel.currentIndex = Math.max(0, wallCarousel.currentIndex - 1)
                }
            }
            Rectangle {
                visible: wallCarousel.currentIndex < page.carouselWalls.length - 1
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                width: 40; height: 40; radius: 20
                color: nextArea.containsMouse ? Theme.surfaceHighest : (Atomic.on ? Theme.alpha(Theme.surface, 0.78) : Theme.alpha(Theme.surfaceContainer, 0.92))
                border.width: 1; border.color: Theme.alpha(Theme.fg, 0.14)
                Icon { anchors.centerIn: parent; text: "chevron_right"; size: 22; color: Theme.fg }
                MouseArea {
                    id: nextArea
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: wallCarousel.currentIndex = Math.min(page.carouselWalls.length - 1, wallCarousel.currentIndex + 1)
                }
            }
        }

        // Nombre, resolución/tipo y botón de aplicar del fondo enfocado
        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                Txt {
                    Layout.fillWidth: true
                    text: page.focusedWall ? (page.focusedWall.title || "Fondo") : ""
                    font.weight: Font.Bold
                    font.pixelSize: Theme.textNormal + 1
                }
                Txt {
                    Layout.fillWidth: true
                    color: Theme.fgMuted
                    font.pixelSize: Theme.textSmall
                    text: {
                        const w = page.focusedWall;
                        if (!w) return "";
                        if (w.path === "ranitax:live") return "Escena interactiva · 2560×1440";
                        const kindTxt = (w.kind === "video" || Settings.isAnimated(w.path)) ? "Fondo animado" : "2560×1440 · Imagen";
                        return kindTxt + (w.origin === "sistema" ? " · RanitaxOS" : " · " + w.origin);
                    }
                }
            }
            PillButton {
                readonly property bool isApplied: !!page.focusedWall && page.focusedWall.path === Settings.appearance.wallpaper
                text: isApplied ? "Aplicado" : "Aplicar fondo"
                icon: isApplied ? "check_circle" : "wallpaper"
                strong: !isApplied
                enabled_: !isApplied && !!page.focusedWall
                onClicked: if (page.focusedWall) page.setWallpaper(page.focusedWall.path)
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            PillButton { text: "Elegir imagen o video…"; icon: "add_photo_alternate"; onClicked: wallDialog.open() }
            PillButton { text: "Añadir carpeta…"; icon: "create_new_folder"; onClicked: dirDialog.open() }
            Item { Layout.fillWidth: true }
            Txt { text: "También puedes usar Super + W"; color: Theme.fgMuted; font.pixelSize: Theme.textSmall }
        }

        // Carpetas personalizadas
        Flow {
            visible: page.wallDirs.length > 0
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: page.wallDirs
                Rectangle {
                    required property string modelData
                    implicitWidth: dirRow.implicitWidth + 18
                    implicitHeight: 32
                    radius: 16
                    color: Theme.surfaceHigh
                    border.width: 1; border.color: Theme.alpha(Theme.fg, 0.1)
                    RowLayout {
                        id: dirRow
                        anchors.centerIn: parent
                        spacing: 6
                        Icon { text: "folder"; size: 16; color: Theme.primary }
                        Txt { text: modelData; font.pixelSize: Theme.textSmall; elide: Text.ElideMiddle; Layout.maximumWidth: 260 }
                        IconButton {
                            icon: "close"; width: 22; height: 22; iconSize: 14
                            onClicked: Settings.removeWallpaperDir(modelData)
                        }
                    }
                }
            }
        }

        OptionRow {
            title: "Steam Workshop (Wallpaper Engine)"
            help: page.omittedCount > 0
                ? "Se muestran fondos de video. Se omitieron " + page.omittedCount + " de tipo escena o web no reproducibles."
                : "Detecta automáticamente fondos de video en ~/.local/share/Steam/steamapps/workshop/content/431960/."
            icon: "movie"
            Toggle {
                checked: page.workshopOn
                onToggled: v => Settings.set("appearance", "workshopEnabled", v)
            }
        }
    }
    FileDialog {
        id: wallDialog
        title: "Elegir fondo de pantalla"
        nameFilters: ["Imágenes y fondos animados (*.png *.jpg *.jpeg *.webp *.gif *.mp4 *.webm *.mkv *.mov *.m4v)"]
        onAccepted: {
            page.setWallpaper(decodeURIComponent(selectedFile.toString().replace(/^file:\/\//, "")));
            page.wallTab = "mine";
            page.reloadWalls();
        }
    }
    FolderDialog {
        id: dirDialog
        title: "Añadir carpeta de fondos"
        onAccepted: Settings.addWallpaperDir(decodeURIComponent(selectedFolder.toString().replace(/^file:\/\//, "")))
    }

    // ------------------------------------------------------ íconos
    Group {
        title: "Íconos"
        help: Icons.installing ? "Descargando los íconos… el escritorio se recarga un segundo al terminar."
                               : "Las carpetas toman el color de tu escritorio. Al cambiarlos, el escritorio se recarga un segundo."
        icon: "interests"
        GridLayout {
            Layout.fillWidth: true
            columns: Math.min(page.width > 760 ? 3 : 2, Math.max(1, Icons.packs.length))
            columnSpacing: 14; rowSpacing: 14
            Repeater {
                model: Icons.packs
                ChoiceCard {
                    id: icc
                    required property var modelData
                    title: modelData.name
                    help: Icons.installing === modelData.id ? "Descargando…" : Icons.installed[modelData.id] ? modelData.desc : modelData.desc + " Se descarga (" + modelData.size + ")."
                    selected: Icons.current === modelData.id
                    previewHeight: 86
                    onClicked: Icons.choose(modelData.id)
                    Rectangle {
                        anchors.fill: parent; color: Theme.alpha(Theme.fg, 0.04)
                        Image { anchors.fill: parent; anchors.margins: 10; fillMode: Image.PreserveAspectFit; source: Icons.preview(icc.modelData.id); sourceSize: Qt.size(600, 150); asynchronous: true; cache: false }
                    }
                }
            }
        }
    }

    // ------------------------------------------------------ efecto vidrio
    Group {
        id: glassG
        title: "Efecto vidrio"
        help: "Partes translúcidas que dejan ver el fondo desenfocado detrás, como un cristal."
        icon: "blur_on"

        readonly property var parts: [
            { k: "bar", t: "Barra superior", i: "top_panel_open" },
            { k: "dock", t: "Barra de tareas", i: "dock_to_bottom" },
            { k: "panels", t: "Menús y paneles", i: "dashboard" },
            { k: "windows", t: "Ventanas de apps", i: "web_asset" },
        ]

        // vista previa: tarjeta de vidrio sobre tu fondo
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 150
            radius: Theme.radiusLarge
            clip: true
            layer.enabled: Theme.clipLayers; layer.effect: RoundClip { radius: Theme.radiusLarge }
            color: Theme.surfaceHigh
            // El fondo vivo (la charca) no es una imagen: se dibuja su degradado de noche.
            readonly property bool live: Settings.appearance.wallpaper === "ranitax:live"
            Gradient {
                id: liveGradient
                GradientStop { position: 0; color: Theme.surface }
                GradientStop { position: 0.6; color: Theme.surfaceLow }
                GradientStop { position: 1; color: Theme.surfaceContainer }
            }
            Rectangle {
                anchors.fill: parent
                visible: parent.live
                gradient: liveGradient
                opacity: 0.9
            }
            Image {
                anchors.fill: parent
                visible: !parent.live && Settings.appearance.wallpaper !== ""
                source: visible ? Settings.stillUrl(Settings.appearance.wallpaper) : ""
                sourceSize: Qt.size(800, 300)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
            }
            Rectangle {
                anchors.centerIn: parent
                width: 360; height: 90; radius: Theme.radiusLarge
                color: Theme.alpha(Theme.panelBase, Settings.appearance.panelOpacity)
                border.width: 1; border.color: Theme.alpha(Theme.fg, 0.14)
                Txt { anchors.centerIn: parent; text: "Así se ve el vidrio"; font.weight: Font.Bold; font.pixelSize: Theme.textLarge }
            }
        }

        Txt { text: "Dónde se aplica"; font.weight: Font.DemiBold }
        Flow {
            Layout.fillWidth: true
            spacing: 10
            Repeater {
                model: glassG.parts
                Rectangle {
                    id: gp
                    required property var modelData
                    readonly property bool on: Settings.appearance.glass[modelData.k]
                    width: gpRow.implicitWidth + 28; height: 42; radius: 21
                    color: on ? Theme.primaryContainer : gpArea.containsMouse ? Theme.surfaceHighest : Theme.surfaceHigh
                    border.width: on ? 0 : 1; border.color: Theme.alpha(Theme.fg, 0.1)
                    Behavior on color { ColorAnimation { duration: Theme.animFast } }
                    Row {
                        id: gpRow
                        anchors.centerIn: parent
                        spacing: 8
                        Icon { anchors.verticalCenter: parent.verticalCenter; text: gp.on ? "check_circle" : gp.modelData.i; size: 18; fill: gp.on ? 1 : 0; color: gp.on ? Theme.primaryContainerFg : Theme.fg }
                        Txt { anchors.verticalCenter: parent.verticalCenter; text: gp.modelData.t; font.weight: Font.DemiBold; color: gp.on ? Theme.primaryContainerFg : Theme.fg }
                    }
                    MouseArea {
                        id: gpArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Settings.setPath("appearance.glass." + gp.modelData.k, !gp.on)
                    }
                }
            }
        }

        OptionRow {
            title: "Opacidad de barras y paneles"
            help: "Más bajo = más transparente."
            Slider {
                implicitWidth: 240
                from: 0.4; to: 1; step: 0.02
                value: Settings.appearance.panelOpacity
                text: Math.round(_shown * 100) + " %"
                live: true
                onMoved: v => Settings.set("appearance", "panelOpacity", v)
            }
        }
        OptionRow {
            title: "Claridad del cristal"
            help: "Con Atomic: qué tanto deja ver el fondo el cristal de la barra de arriba."
            visible: Atomic.on
            Slider {
                implicitWidth: 240
                from: 0.6; to: 1; step: 0.02
                value: Settings.appearance.glassClarity ?? 0.84
                text: Math.round((_shown - 0.6) / 0.4 * 100) + " %"
                live: true
                onMoved: v => Settings.set("appearance", "glassClarity", v)
            }
        }
        OptionRow {
            title: "Color del vidrio"
            help: "Un tinte suave en barras y paneles."
            Row {
                spacing: 8
                Repeater {
                    model: [{ v: "", t: "Neutro" }, { v: "accent", t: "Acento" }, { v: "#4FD8FF" }, { v: "#6A5CFF" }, { v: "#B14DFF" },
                            { v: "#FF4F8B" }, { v: "#FF8A3D" }, { v: "#2ECC71" }]
                    Rectangle {
                        id: tint
                        required property var modelData
                        readonly property bool on: (Settings.appearance.glassTint ?? "") === modelData.v
                        width: modelData.t ? tintTxt.implicitWidth + 24 : 30; height: 30; radius: 15
                        color: modelData.t ? (on ? Theme.primaryContainer : Theme.surfaceHigh) : modelData.v
                        border.width: on ? 3 : 1
                        border.color: on ? Theme.fg : Theme.alpha(Theme.fg, 0.15)
                        Txt { id: tintTxt; visible: !!tint.modelData.t; anchors.centerIn: parent; text: tint.modelData.t ?? ""
                              font.pixelSize: Theme.textSmall; font.weight: Font.DemiBold; color: tint.on ? Theme.primaryContainerFg : Theme.fg }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: Settings.set("appearance", "glassTint", tint.modelData.v) }
                    }
                }
            }
        }
        OptionRow {
            visible: Settings.appearance.glass.windows
            title: "Opacidad de las ventanas de apps"
            help: "Las ventanas se vuelven translúcidas (sin desenfoque). Se aplica a las que abras desde ahora; muy bajo puede costar leer."
            Slider {
                implicitWidth: 240
                from: 0.6; to: 1; step: 0.02
                value: Settings.appearance.windowOpacity
                text: Math.round(_shown * 100) + " %"
                onMoved: v => Settings.set("appearance", "windowOpacity", v)
            }
        }
        OptionRow {
            title: "Desenfoque detrás"
            help: "Desenfoca lo que hay detrás del vidrio. Consume algo de gráfica (en máquinas virtuales se desactiva solo)."
            Toggle { checked: Settings.appearance.blur; onToggled: c => Settings.set("appearance", "blur", c) }
        }
    }

    // --------------------------------------------------------------- texto
    Group {
        title: "Texto"
        icon: "format_size"
        advanced: true
        OptionRow {
            title: "Tamaño del texto"
            help: "Afecta a la barra, menús y paneles."
            Segmented {
                options: [{ v: 0.9, t: "Pequeño" }, { v: 1.0, t: "Normal" }, { v: 1.12, t: "Grande" }]
                value: Settings.appearance.textScale
                onPicked: v => Settings.set("appearance", "textScale", v)
            }
        }
    }

    MoreOptions { hint: "tamaño del texto" }
}
