import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services
import qs.components

// Menú de apps (Super) y historial del portapapeles (Super + V).
PanelWindow {
    id: win

    readonly property bool clipMode: Shell.clipboardMode

    // con Serpantium, el menú de apps es SerpLauncher (aquí queda el portapapeles)
    readonly property bool open: Shell.launcherOpen && (!Serp.on || Shell.clipboardMode)
    visible: open || card.enter > 0.001
    screen: Wm.screen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "ranitax-launcher"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: Theme.alpha(Theme.scrim, 0.22 * card.enter)

    readonly property string user: Quickshell.env("USER") ?? ""

    function syncOpen(): void {
        menuIndex = -1;
        enterAnim.to = open ? 1 : 0;
        enterAnim.duration = open ? 340 : 170;
        enterAnim.easing.type = open ? Theme.easeOpen : Easing.InCubic;
        enterAnim.restart();
        if (!open)
            return;
        category = "all";
        search.text = "";
        search.forceActiveFocus();
        if (clipMode)
            Clipboard.refresh();
        else
            Apps.refreshIfStale();
    }
    onOpenChanged: syncOpen()
    Component.onCompleted: if (open) syncOpen()
    Component.onDestruction: Qt.callLater(gc)

    property string category: "all"

    function matchesCategory(app): bool {
        if (category === "all") return true;
        const cats = String(app?.categories ?? "").toLowerCase();
        if (category === "games") return /\bgame\b/.test(cats);
        if (category === "internet") return /\b(network|webbrowser|instantmessaging|email)\b/.test(cats);
        if (category === "system") return /\b(system|settings|utility|terminalemulator|filemanager)\b/.test(cats);
        return true;
    }

    // Evaluador aritmético seguro (sin eval) para cálculos rápidos en el buscador.
    function evalMath(raw: string): string {
        const s = raw.replace(/\s+/g, "");
        if (!/^[0-9+\-*/().]+$/.test(s) || !/[+\-*/]/.test(s)) return "";
        let i = 0;
        function parseExpr() {
            let v = parseTerm();
            while (i < s.length && (s[i] === "+" || s[i] === "-")) {
                const op = s[i++];
                v = op === "+" ? v + parseTerm() : v - parseTerm();
            }
            return v;
        }
        function parseTerm() {
            let v = parseFactor();
            while (i < s.length && (s[i] === "*" || s[i] === "/")) {
                const op = s[i++];
                const rhs = parseFactor();
                v = op === "*" ? v * rhs : rhs === 0 ? NaN : v / rhs;
            }
            return v;
        }
        function parseFactor() {
            if (s[i] === "-") { i++; return -parseFactor(); }
            if (s[i] === "+") { i++; return parseFactor(); }
            if (s[i] === "(") {
                i++;
                const v = parseExpr();
                if (s[i++] !== ")") return NaN;
                return v;
            }
            const start = i;
            while (i < s.length && /[0-9.]/.test(s[i])) i++;
            return i === start ? NaN : Number(s.slice(start, i));
        }
        const res = parseExpr();
        if (i !== s.length || !isFinite(res)) return "";
        return Number.isInteger(res) ? String(res) : String(Math.round(res * 1e6) / 1e6);
    }

    readonly property string calcResult: !clipMode ? evalMath(search.text) : ""
    readonly property string runCmd: !clipMode && search.text.trim().startsWith(">") ? search.text.trim().slice(1).trim() : ""
    readonly property var results: clipMode
        ? Clipboard.entries.filter(e => Apps.normalize(e.text).includes(Apps.normalize(search.text)))
        : (runCmd !== "" ? [] : Apps.search(search.text).filter(a => matchesCategory(a)))

    // clic derecho sobre una app: anclar al escritorio o fijar en la barra
    property int menuIndex: -1
    property point menuPos: Qt.point(0, 0)
    readonly property var menuApp: menuIndex >= 0 && !clipMode ? (results[menuIndex] ?? null) : null

    // Resalta en el nombre la parte que coincide con lo buscado (acento del sistema). Si la coincidencia fue
    // por normalización (acentos/mayúsculas que no calzan letra a letra), devuelve el nombre sin resaltar.
    function highlightName(name: string, q: string): string {
        const s = name || "";
        const query = (q || "").trim();
        const esc = t => t.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
        if (!query) return esc(s);
        const i = s.toLowerCase().indexOf(query.toLowerCase());
        if (i < 0) return esc(s);
        return esc(s.slice(0, i)) + '<b><font color="' + String(Theme.primary) + '">'
             + esc(s.slice(i, i + query.length)) + '</font></b>' + esc(s.slice(i + query.length));
    }

    function copyCalc(): void {
        if (!calcResult) return;
        Quickshell.execDetached(["wl-copy", calcResult]);
        Shell.launcherOpen = false;
    }

    function execRunCmd(): void {
        if (!runCmd) return;
        Quickshell.execDetached(["sh", "-c", runCmd]);
        Shell.launcherOpen = false;
    }

    function activate(index: int): void {
        if (runCmd !== "") {
            execRunCmd();
            return;
        }
        if (calcResult && results.length === 0) {
            copyCalc();
            return;
        }
        const item = results[index];
        if (!item) {
            if (!clipMode && search.text.trim() !== "") Shell.storeSearch(search.text);
            return;
        }
        if (clipMode)
            Clipboard.copy(item);
        else
            Apps.launch(item);
        Shell.launcherOpen = false;
    }

    // Clic fuera de la tarjeta: cerrar
    MouseArea {
        anchors.fill: parent
        enabled: win.open
        onClicked: Shell.launcherOpen = false
    }

    Card {
        id: card

        // Se abre desde la barra de tareas, como el menú Inicio de Windows 11 (arriba si la barra está arriba)
        property real enter: 0
        readonly property bool fromTop: !Serp.on && Settings.dock.position === "top"
        // Personalizar → Menú Inicio: center (tarjeta sobre la barra) · corner (desde la esquina, como Windows 10)
        // · full (pantalla completa). En el portapapeles (Super + V) siempre la tarjeta.
        // Con el diseño macOS no se abre desde la esquina (esa es del menú Ranitax): sale sobre el Dock.
        readonly property string style: {
            const s = win.clipMode ? "center" : (Settings.layout.launcher || "center");
            return s === "corner" && Shell.macLayout ? "center" : s;
        }
        readonly property bool full: style === "full"
        x: full ? 40 : style === "corner" ? 12 : Math.round((parent.width - width) / 2)
        y: full ? (fromTop ? 78 : 40) : fromTop ? 78 : parent.height - height - 78
        width: full ? parent.width - 80 : style === "corner" ? Math.min(560, parent.width - 24) : Math.min(720, parent.width - 40)
        height: full ? parent.height - 78 - 40 - (fromTop ? 0 : 38) : Math.min(640, parent.height - 78 - 70)
        color: Theme.alpha(Theme.surface, Theme.glassOpacity("panels"))
        opacity: Math.min(1, enter * 1.3)
        scale: 0.96 + 0.04 * enter
        transformOrigin: fromTop ? Item.Top : Item.Bottom
        transform: Translate { y: (1 - card.enter) * (card.fromTop ? -40 : 40) }
        NumberAnimation { id: enterAnim; target: card; property: "enter"; easing.overshoot: 1.05 }

        AccentLine {}

        MouseArea { anchors.fill: parent; onClicked: win.menuIndex = -1 }  // no cerrar al hacer clic dentro

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 14

            // Buscador
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 52
                radius: height / 2
                color: Theme.surfaceHigh
                border.width: search.activeFocus ? 2 : 0
                border.color: Theme.primary

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 18
                    spacing: 12

                    Icon {
                        text: win.clipMode ? "content_paste" : "search"
                        size: 22
                        color: Theme.fgMuted
                    }

                    TextInput {
                        id: search
                        Layout.fillWidth: true
                        font.family: Theme.font
                        font.pixelSize: Theme.textLarge
                        color: Theme.fg
                        selectionColor: Theme.primary
                        selectedTextColor: Theme.primaryFg
                        clip: true
                        onTextChanged: grid.currentIndex = 0

                        Txt {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !search.text
                            text: win.clipMode ? "Busca en lo que copiaste…" : "Busca apps, juegos, cálculo o «> comando»…"
                            font.pixelSize: Theme.textLarge
                            color: Theme.fgMuted
                        }

                        Keys.onEscapePressed: Shell.launcherOpen = false
                        Keys.onReturnPressed: win.activate(grid.currentIndex)
                        Keys.onEnterPressed: win.activate(grid.currentIndex)
                        Keys.onPressed: e => {
                            const cols = win.clipMode ? 1 : grid.columns;
                            if (e.key === Qt.Key_Down) grid.currentIndex = Math.min(win.results.length - 1, grid.currentIndex + cols);
                            else if (e.key === Qt.Key_Up) grid.currentIndex = Math.max(0, grid.currentIndex - cols);
                            else if (e.key === Qt.Key_Right && !win.clipMode && search.cursorPosition === search.text.length) grid.currentIndex = Math.min(win.results.length - 1, grid.currentIndex + 1);
                            else if (e.key === Qt.Key_Left && !win.clipMode && search.cursorPosition === 0) grid.currentIndex = Math.max(0, grid.currentIndex - 1);
                            else return;
                            e.accepted = true;
                        }
                    }

                    Txt {
                        visible: win.clipMode && Clipboard.entries.length > 0
                        text: "Borrar todo"
                        color: Theme.primary
                        font.weight: Font.DemiBold
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Clipboard.clear()
                        }
                    }
                }
            }

            // Filtros de categoría discretos
            Row {
                visible: !win.clipMode
                spacing: 6
                Repeater {
                    model: [
                        { id: "all", label: "Todas" },
                        { id: "games", label: "Juegos" },
                        { id: "internet", label: "Internet" },
                        { id: "system", label: "Sistema" },
                    ]
                    Rectangle {
                        required property var modelData
                        readonly property bool active: win.category === modelData.id
                        implicitWidth: catTxt.implicitWidth + 22
                        implicitHeight: 28
                        radius: 14
                        color: active ? Theme.primary : catArea.containsMouse ? Theme.surfaceHighest : Theme.surfaceHigh
                        Behavior on color { ColorAnimation { duration: Theme.animFast } }
                        Txt {
                            id: catTxt
                            anchors.centerIn: parent
                            text: modelData.label
                            font.pixelSize: Theme.textSmall
                            font.weight: active ? Font.DemiBold : Font.Normal
                            color: active ? Theme.primaryFg : Theme.fgMuted
                        }
                        MouseArea {
                            id: catArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { win.category = modelData.id; grid.currentIndex = 0; }
                        }
                    }
                }
            }

            // Ejecución rápida de comando (> comando, estilo KRunner / Spotlight)
            Rectangle {
                visible: win.runCmd !== ""
                Layout.fillWidth: true
                implicitHeight: 46
                radius: Theme.radius
                color: Theme.alpha(Theme.primary, 0.14)
                border.width: 1
                border.color: Theme.alpha(Theme.primary, 0.45)
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    spacing: 10
                    Icon { text: "terminal"; size: 18; color: Theme.primary }
                    Txt { text: win.runCmd; font.weight: Font.Bold; elide: Text.ElideRight; Layout.fillWidth: true }
                    Txt { text: "Enter para ejecutar"; color: Theme.fgMuted; font.pixelSize: Theme.textSmall }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.execRunCmd() }
            }

            // Resultado rápido de cálculo aritmético
            Rectangle {
                visible: win.calcResult !== ""
                Layout.fillWidth: true
                implicitHeight: 44
                radius: Theme.radius
                color: Theme.alpha(Theme.primary, 0.14)
                border.width: 1
                border.color: Theme.alpha(Theme.primary, 0.45)
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    spacing: 10
                    Icon { text: "calculate"; size: 18; color: Theme.primary }
                    Txt { text: "Resultado rápido (clic para copiar)"; color: Theme.fgMuted; font.pixelSize: Theme.textSmall; Layout.fillWidth: true }
                    Txt { text: "= " + win.calcResult; color: Theme.primary; font.weight: Font.Bold; font.pixelSize: Theme.textLarge }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.copyCalc() }
            }

            // Resultados
            GridView {
                id: grid

                readonly property int columns: win.clipMode ? 1 : Math.max(1, Math.floor(width / 132))

                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: win.results
                cellWidth: win.clipMode ? width : width / columns
                cellHeight: win.clipMode ? 52 : 118
                currentIndex: 0
                highlightFollowsCurrentItem: true
                highlightMoveDuration: Theme.animFast
                boundsBehavior: Flickable.StopAtBounds

                highlight: Rectangle {
                    radius: Theme.radius
                    color: Theme.alpha(Theme.primary, 0.16)
                    border.width: 1
                    border.color: Theme.alpha(Theme.primary, 0.4)
                }

                delegate: Item {
                    id: cell
                    required property var modelData
                    required property int index

                    width: grid.cellWidth
                    height: grid.cellHeight

                    // entrada escalonada al abrir el menú (no al filtrar: sería un parpadeo en cada tecla)
                    readonly property bool doAppear: win.visible && search.text === "" && Theme.animMult > 0
                    opacity: doAppear ? 0 : 1
                    scale: doAppear ? 0.9 : 1
                    Component.onCompleted: if (doAppear) appearAnim.start()
                    SequentialAnimation {
                        id: appearAnim
                        PauseAnimation { duration: Math.min(cell.index, 12) * 18 }
                        ParallelAnimation {
                            NumberAnimation { target: cell; property: "opacity"; from: 0; to: 1; duration: Theme.anim; easing.type: Easing.OutCubic }
                            NumberAnimation { target: cell; property: "scale"; from: 0.9; to: 1; duration: Theme.anim; easing.type: Theme.easeOpen }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: 3
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onEntered: grid.currentIndex = cell.index
                        onClicked: e => {
                            if (e.button === Qt.RightButton && !win.clipMode) {
                                const p = cell.mapToItem(card, e.x, e.y);
                                win.menuPos = p;      // el menú se acomoda solo con su alto real (ver appMenu)
                                win.menuIndex = cell.index;
                            } else {
                                win.menuIndex = -1;
                                win.activate(cell.index);
                            }
                        }
                    }

                    // Modo apps: ícono grande y nombre
                    ColumnLayout {
                        visible: !win.clipMode
                        anchors.centerIn: parent
                        width: parent.width - 16
                        spacing: 8

                        AppIcon {
                            Layout.alignment: Qt.AlignHCenter
                            size: 52
                            name: win.clipMode ? "" : cell.modelData.icon
                        }
                        Txt {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            textFormat: Text.StyledText
                            text: win.clipMode ? "" : win.highlightName(cell.modelData.name, search.text)
                            font.pixelSize: Theme.textSmall + 1
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                        }
                    }

                    // Modo portapapeles: una línea por elemento
                    RowLayout {
                        visible: win.clipMode
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        spacing: 12
                        Icon {
                            text: win.clipMode && cell.modelData.isImage ? "image" : "notes"
                            color: Theme.fgMuted
                        }
                        Txt {
                            Layout.fillWidth: true
                            text: win.clipMode ? (cell.modelData.isImage ? "Imagen" : cell.modelData.text) : ""
                            maximumLineCount: 1
                        }
                        IconButton {
                            visible: win.clipMode
                            icon: "close"
                            iconSize: 16
                            onClicked: Clipboard.remove(cell.modelData)
                        }
                    }
                }

                // Sin resultados: en apps, ofrece buscarla en Ranitax Store (Enter hace lo mismo)
                ColumnLayout {
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 32, 420)
                    visible: win.results.length === 0 && win.calcResult === "" && win.runCmd === ""
                    spacing: 12
                    Txt {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: win.clipMode ? "Aún no has copiado nada" : "Sin resultados para «" + search.text + "»"
                        color: Theme.fgMuted
                        elide: Text.ElideRight
                    }
                    PillButton {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.maximumWidth: parent.width
                        visible: !win.clipMode && search.text.trim() !== ""
                        icon: "storefront"
                        text: "Buscar «" + search.text.trim() + "» en Ranitax Store"
                        strong: true
                        onClicked: Shell.storeSearch(search.text)
                    }
                }
            }

            // Pie: usuario, ayuda y apagado (como en Windows 11)
            Rectangle {
                Layout.fillWidth: true
                Layout.leftMargin: -18
                Layout.rightMargin: -18
                Layout.bottomMargin: -18
                implicitHeight: 60
                color: Atomic.on ? Qt.rgba(0, 0, 0, 0.22) : Theme.alpha(Theme.surfaceLow, 0.9)
                bottomLeftRadius: card.radius
                bottomRightRadius: card.radius
                Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: Theme.alpha(Theme.fg, 0.06) }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 20
                    anchors.rightMargin: 14
                    spacing: 10
                    Rectangle {
                        implicitWidth: 34; implicitHeight: 34; radius: 17
                        color: Theme.primary
                        Txt { anchors.centerIn: parent; text: win.user.charAt(0).toUpperCase(); color: Theme.primaryFg; font.weight: Font.Bold }
                    }
                    Txt { text: win.user; font.weight: Font.DemiBold }
                    Txt {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: win.clipMode ? "Enter para copiar · Esc para cerrar" : "Enter para abrir · Esc para cerrar"
                        font.pixelSize: Theme.textSmall
                        color: Theme.alpha(Theme.fgMuted, 0.75)
                    }
                    IconButton {
                        icon: "settings"
                        onClicked: { Shell.launcherOpen = false; Quickshell.execDetached(["ranitax-centro", "ajustes"]); }
                    }
                    IconButton {
                        icon: "power_settings_new"
                        onClicked: { Shell.launcherOpen = false; Shell.toggleSession(); }
                    }
                }
            }
        }

        // menú de clic derecho de una app
        Rectangle {
            id: appMenu
            visible: win.menuApp !== null
            // dentro de la tarjeta; si no cabe bajo el clic, se abre hacia arriba
            x: Math.max(10, Math.min(win.menuPos.x, card.width - width - 10))
            y: Math.max(10, win.menuPos.y + height <= card.height - 10 ? win.menuPos.y : win.menuPos.y - height)
            z: 50
            width: 240; height: amCol.implicitHeight + 12
            radius: Theme.radius
            color: Theme.alpha(Theme.surface, 0.98)
            border.width: 1; border.color: Theme.outlineVariant
            readonly property bool pinned: win.menuApp ? (Settings.dock.pinned ?? []).indexOf(win.menuApp.id) >= 0 : false
            Column {
                id: amCol
                x: 6; y: 6; width: parent.width - 12
                Repeater {
                    model: [
                        { i: "desktop_windows", t: "Anclar al escritorio",
                          f: () => { Desktop.pinApp(win.menuApp.id); Shell.launcherOpen = false; } },
                        { i: appMenu.pinned ? "keep_off" : "keep", t: appMenu.pinned ? "Quitar de la barra" : "Fijar en la barra",
                          f: () => Wm.togglePin(win.menuApp.id) },
                        { i: "visibility_off", t: "Quitar del menú",
                          f: () => Apps.hide(win.menuApp.id) },
                    ]
                    Rectangle {
                        id: amRow
                        required property var modelData
                        width: amCol.width; height: 38; radius: Theme.radiusSmall
                        color: amArea.containsMouse ? Theme.surfaceHigh : "transparent"
                        Icon { x: 12; anchors.verticalCenter: parent.verticalCenter; text: amRow.modelData.i; size: 19; color: Theme.fgMuted }
                        Txt { x: 42; width: parent.width - 50; anchors.verticalCenter: parent.verticalCenter; text: amRow.modelData.t; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
                        MouseArea {
                            id: amArea
                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { const f = amRow.modelData.f; f(); win.menuIndex = -1; }
                        }
                    }
                }
            }
        }
    }

    // «Salto de nenúfar»: al abrir el Menú Inicio, una onda de charca brota desde el Dock,
    // como una ranita saltando sobre el agua. Gateado por su interruptor y por animMult, así
    // que apagado o en modo juego no existe (coste cero: el Loader queda inactivo).
    Loader {
        id: lily
        active: Settings.appearance.lilyRipple && Theme.animMult > 0 && !win.clipMode
        anchors.fill: parent
        z: -1                                   // detrás de la tarjeta
        property int ping: 0
        Connections {
            target: win
            enabled: lily.active
            function onOpenChanged(): void { if (win.open) lily.ping++; }
        }
        sourceComponent: Item {
            // origen: el centro horizontal de la tarjeta, a la altura del Dock de donde sale
            readonly property real ox: card.x + card.width / 2
            readonly property real oy: card.fromTop ? 78 : lily.height - 78
            Repeater {
                model: 3
                Rectangle {
                    id: ring
                    required property int index
                    readonly property real reach: 260
                    width: reach; height: reach; radius: reach / 2
                    x: parent.ox - reach / 2
                    y: parent.oy - reach / 2
                    color: "transparent"
                    border.width: 2
                    border.color: Theme.primary
                    opacity: 0
                    scale: 0.15
                    Connections {
                        target: lily
                        function onPingChanged(): void { if (lily.ping > 0) splash.restart(); }
                    }
                    SequentialAnimation {
                        id: splash
                        PauseAnimation { duration: ring.index * 130 }
                        ParallelAnimation {
                            NumberAnimation { target: ring; property: "scale"; from: 0.15; to: 1; duration: 640; easing.type: Easing.OutCubic }
                            SequentialAnimation {
                                NumberAnimation { target: ring; property: "opacity"; from: 0; to: 0.5; duration: 120 }
                                NumberAnimation { target: ring; property: "opacity"; to: 0; duration: 520; easing.type: Easing.InCubic }
                            }
                        }
                    }
                }
            }
        }
    }
}
