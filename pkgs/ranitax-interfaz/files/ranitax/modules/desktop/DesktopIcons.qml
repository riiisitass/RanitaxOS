import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services
import qs.components
import "../personalize"

// Íconos y menú contextual del escritorio (clic derecho, selección tipo Windows y widgets).
// La superficie queda disponible en todas las pantallas para abrir el menú con clic derecho
// incluso si los íconos están ocultos; los íconos y widgets se dibujan en la pantalla principal.
Scope {
    id: rootScope
    signal addWidgetRequested(string type)
    IpcHandler {
        target: "desktop"
        function pin(id: string): void { Desktop.pinApp(id); }
        function newFolder(): void { Desktop.newFolder(); }
        function addWidget(type: string): void { rootScope.addWidgetRequested(type); }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win

            required property ShellScreen modelData
            readonly property bool isPrimary: Shell.isPrimaryScreen(modelData)
            readonly property var widgets: Settings.appearance.desktopWidgets ?? []
            screen: modelData
            visible: true
            WlrLayershell.namespace: "ranitax-desktop-icons"
            WlrLayershell.layer: WlrLayer.Bottom
            // las notas necesitan el teclado (solo cuando se hace clic en ellas)
            WlrLayershell.keyboardFocus: widgets.some(x => x.type === "notes") || clockPillPrompt || mediaPillPrompt || clockEditId !== "" ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Normal          // respeta la barra y el dock
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"

            readonly property int cellW: 96
            readonly property int cellH: 108
            readonly property int pad: 14
            readonly property int rows: Math.max(1, Math.floor((height - 2 * pad) / cellH))
            readonly property int cols: Math.max(1, Math.floor((width - 2 * pad) / cellW))
            // se recalcula cuando cambian los archivos o las casillas guardadas
            property var slots: ({})
            function relayout(): void { slots = Desktop.layout(rows); }
            onRowsChanged: relayout()
            Connections { target: Desktop.files; function onCountChanged() { win.relayout(); } }
            Connections { target: Desktop; function onDirChanged() { win.relayout(); } }
            Timer { interval: 400; running: true; onTriggered: win.relayout() }   // la carpeta termina de leerse

            property string selected: ""
            property var selectedKeys: []
            // arrastre de una selección múltiple: el ícono tomado y cuánto se movió (los demás lo siguen)
            property string dragKey: ""
            property real dragDX: 0
            property real dragDY: 0
            property bool selActive: false
            property real selX1: 0
            property real selY1: 0
            property real selX2: 0
            property real selY2: 0

            // menú: "" = cerrado; si no, a qué ícono pertenece ("" de escritorio vacío → "\u0002")
            property string menuFor: ""
            property var menuItem: null
            property point menuAt: Qt.point(0, 0)
            function openMenu(key: string, item: var, x: real, y: real): void {
                menuFor = key; menuItem = item;
                // se guarda el punto del clic tal cual: el menú se acomoda solo (ver x/y del menú) cuando ya
                // sabe su alto; antes se ajustaba con el alto del menú anterior y quedaba bajo el borde o el dock
                menuAt = Qt.point(x, y);
            }
            function closeMenu(): void { menuFor = ""; menuItem = null; }
            // archivos de la selección múltiple (sin la papelera, que no se abre ni se borra en grupo)
            function selectedFiles(): var { return selectedKeys.filter(k => !k.startsWith("\u0001")); }
            function openSelected(): void {
                for (const k of selectedFiles()) Desktop.open(Desktop.dir + "/" + k, /\.desktop$/i.test(k));
            }
            // a la papelera con animación: cada ícono vuela a la Papelera y se encoge; recién ahí se mueve el archivo
            signal trashRequested(var keys)
            function trashSelected(): void {
                trashRequested(selectedFiles());
                selectedKeys = [];
            }
            Connections { target: Wm; function onActiveChanged() { if (Wm.active) win.closeMenu(); } }
            Connections { target: Shell; function onLauncherOpenChanged() { if (Shell.launcherOpen) win.closeMenu(); } }

            function updateSelection(): void {
                if (!win.isPrimary || !Desktop.enabled || Desktop.dir === "") {
                    win.selectedKeys = [];
                    return;
                }
                const rx = Math.min(selX1, selX2);
                const ry = Math.min(selY1, selY2);
                const rw = Math.abs(selX2 - selX1);
                const rh = Math.abs(selY2 - selY1);
                if (rw <= 4 && rh <= 4) {
                    win.selectedKeys = [];
                    return;
                }
                const hits = [];
                const keys = Object.keys(win.slots);
                for (let i = 0; i < keys.length; i++) {
                    const k = keys[i];
                    const s = win.slots[k];
                    if (!s) continue;
                    const ix = win.pad + s[0] * win.cellW + 3;
                    const iy = win.pad + s[1] * win.cellH + 3;
                    const iw = win.cellW - 6;
                    const ih = win.cellH - 6;
                    if (ix < rx + rw && ix + iw > rx && iy < ry + rh && iy + ih > ry)
                        hits.push(k);
                }
                win.selectedKeys = hits;
            }

            // escritorio vacío: selección con recuadro estilo Windows y menú contextual
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onPressed: e => {
                    win.selected = "";
                    if (e.button === Qt.RightButton) {
                        win.selectedKeys = [];
                        win.selActive = false;
                        win.openMenu("\u0002", null, e.x, e.y);
                    } else {
                        win.closeMenu();
                        win.selectedKeys = [];
                        win.selX1 = e.x;
                        win.selY1 = e.y;
                        win.selX2 = e.x;
                        win.selY2 = e.y;
                        win.selActive = true;
                    }
                }
                onPositionChanged: e => {
                    if (!win.selActive || !(e.buttons & Qt.LeftButton)) return;
                    win.selX2 = Math.max(0, Math.min(win.width, e.x));
                    win.selY2 = Math.max(0, Math.min(win.height, e.y));
                    win.updateSelection();
                }
                onReleased: {
                    if (win.selActive) {
                        if (Math.abs(win.selX2 - win.selX1) <= 4 && Math.abs(win.selY2 - win.selY1) <= 4)
                            win.selectedKeys = [];
                        win.selActive = false;
                    }
                }
                onCanceled: { win.selActive = false; win.selectedKeys = []; }
            }

            // Recuadro de selección múltiple (colores RanitaxOS)
            Rectangle {
                z: 50
                x: Math.min(win.selX1, win.selX2)
                y: Math.min(win.selY1, win.selY2)
                width: Math.abs(win.selX2 - win.selX1)
                height: Math.abs(win.selY2 - win.selY1)
                visible: win.selActive && (width > 4 || height > 4)
                radius: 4
                color: Theme.alpha(Theme.primary, 0.22)
                border.width: 1
                border.color: Theme.alpha(Theme.primary, 0.85)
            }

            // ------------------------------------------------------------ un ícono
            component DeskIcon: Item {
                id: ic
                property string key: ""           // nombre del archivo (o la Papelera)
                property string path: ""
                property string title: ""
                property string iconName: ""
                property string thumb: ""
                property bool isDesktopFile: false
                readonly property var slot: win.slots[key] ?? [0, 0]
                readonly property real homeX: win.pad + slot[0] * win.cellW
                readonly property real homeY: win.pad + slot[1] * win.cellH
                readonly property bool on: win.selected === key || win.selectedKeys.indexOf(key) >= 0
                readonly property bool follows: win.dragKey !== "" && win.dragKey !== key && win.selectedKeys.indexOf(key) >= 0
                readonly property bool moving: area.drag.active || follows
                visible: win.isPrimary && Desktop.enabled && Desktop.dir !== ""
                width: win.cellW; height: win.cellH
                x: homeX + (follows ? win.dragDX : 0)
                y: homeY + (follows ? win.dragDY : 0)
                z: moving || trashing ? 10 : 0
                Behavior on x { enabled: !ic.moving && !ic.trashing; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on y { enabled: !ic.moving && !ic.trashing; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                opacity: moving ? 0.8 : 1
                onXChanged: if (area.drag.active && win.dragKey === key) win.dragDX = x - homeX
                onYChanged: if (area.drag.active && win.dragKey === key) win.dragDY = y - homeY

                property bool trashing: false
                function throwToTrash(): void {
                    if (trashing || key.startsWith("\u0001")) return;
                    trashing = true;
                    flyX.to = trashIc.x; flyY.to = trashIc.y;
                    fly.start();
                }
                function bump(): void { bumpAnim.restart(); }
                Connections {
                    target: win
                    function onTrashRequested(keys: var): void { if (keys.indexOf(ic.key) >= 0) ic.throwToTrash(); }
                }
                ParallelAnimation {
                    id: fly
                    NumberAnimation { id: flyX; target: ic; property: "x"; duration: 260; easing.type: Easing.InCubic }
                    NumberAnimation { id: flyY; target: ic; property: "y"; duration: 260; easing.type: Easing.InCubic }
                    NumberAnimation { target: ic; property: "scale"; to: 0.25; duration: 260; easing.type: Easing.InCubic }
                    NumberAnimation { target: ic; property: "opacity"; to: 0; duration: 260; easing.type: Easing.InQuad }
                    onFinished: {
                        Desktop.toTrash(ic.path);
                        trashIc.bump();
                        backTimer.start();
                    }
                }
                // si el archivo no se fue (sin permiso, papelera llena), el ícono vuelve a su lugar
                Timer {
                    id: backTimer
                    interval: 1500
                    onTriggered: {
                        ic.trashing = false;
                        ic.scale = 1;
                        ic.opacity = Qt.binding(() => ic.moving ? 0.8 : 1);
                        ic.x = Qt.binding(() => ic.homeX + (ic.follows ? win.dragDX : 0));
                        ic.y = Qt.binding(() => ic.homeY + (ic.follows ? win.dragDY : 0));
                    }
                }
                SequentialAnimation {
                    id: bumpAnim
                    NumberAnimation { target: pic; property: "scale"; to: 1.16; duration: 110; easing.type: Easing.OutQuad }
                    NumberAnimation { target: pic; property: "scale"; to: 1; duration: 220; easing.type: Easing.OutBack }
                }

                Rectangle {
                    anchors.fill: parent; anchors.margins: 3
                    radius: Theme.radiusSmall
                    color: ic.on ? Theme.alpha(Theme.primary, 0.32) : area.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : "transparent"
                    Behavior on color { ColorAnimation { duration: Theme.animFast } }
                    border.width: ic.on ? 1 : 0
                    border.color: Theme.alpha(Theme.primary, 0.7)
                }
                Item {
                    id: pic
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 8; width: 52; height: 52
                    AppIcon { anchors.centerIn: parent; size: 48; name: ic.iconName; visible: ic.thumb === "" }
                    ClippingRectangle {
                        visible: ic.thumb !== ""
                        anchors.centerIn: parent
                        width: 52; height: 40; radius: 6
                        color: "transparent"
                        border.width: 2; border.color: "white"
                        Image { anchors.fill: parent; source: ic.thumb; sourceSize: Qt.size(104, 80); fillMode: Image.PreserveAspectCrop; asynchronous: true }
                    }
                }
                // nombre con sombra, legible sobre cualquier fondo
                Txt {
                    x: 5; y: pic.y + pic.height + 7; width: parent.width - 8
                    horizontalAlignment: Text.AlignHCenter
                    text: ic.title; color: Qt.rgba(0, 0, 0, 0.75)
                    font.pixelSize: Theme.textSmall; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                }
                Txt {
                    x: 4; y: pic.y + pic.height + 6; width: parent.width - 8
                    horizontalAlignment: Text.AlignHCenter
                    text: ic.title; color: "white"
                    font.pixelSize: Theme.textSmall; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                }

                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    drag.target: ic
                    drag.threshold: 8
                    // tomado de una selección múltiple: se arrastra (o se abre el menú) con todos los seleccionados
                    property bool inGroup: false
                    drag.onActiveChanged: if (drag.active && inGroup) { win.dragDX = 0; win.dragDY = 0; win.dragKey = ic.key; }
                    onPressed: e => {
                        inGroup = win.selectedKeys.length > 1 && win.selectedKeys.indexOf(ic.key) >= 0;
                        win.selected = ic.key;
                        if (!inGroup) win.selectedKeys = [];
                        if (e.button === Qt.RightButton) {
                            const p = ic.mapToItem(win.contentItem, e.x, e.y);
                            win.openMenu(inGroup && win.selectedFiles().length > 1 ? "\u0005" : ic.key, ic, p.x, p.y);
                        } else win.closeMenu();
                    }
                    onDoubleClicked: e => { if (e.button === Qt.LeftButton) Desktop.open(ic.path, ic.isDesktopFile); }
                    onCanceled: { win.dragKey = ""; ic.x = Qt.binding(() => ic.homeX + (ic.follows ? win.dragDX : 0)); ic.y = Qt.binding(() => ic.homeY + (ic.follows ? win.dragDY : 0)); }
                    onReleased: e => {
                        const group = win.dragKey === ic.key;
                        win.dragKey = "";
                        if (!drag.active && ic.x === ic.homeX && ic.y === ic.homeY) {
                            // clic simple sobre un ícono de la selección: queda solo ese
                            if (inGroup && e.button === Qt.LeftButton) win.selectedKeys = [];
                            return;
                        }
                        // a la casilla más cercana
                        const c = Math.max(0, Math.min(win.cols - 1, Math.round((ic.x - win.pad) / win.cellW)));
                        const r = Math.max(0, Math.min(win.rows - 1, Math.round((ic.y - win.pad) / win.cellH)));
                        // soltado sobre la Papelera: a la papelera (con toda la selección si era parte de ella)
                        const t = win.slots["\u0001papelera"];
                        if (t && t[0] === c && t[1] === r && !ic.key.startsWith("\u0001")) {
                            if (group && win.selectedFiles().length > 1) win.trashSelected();
                            else ic.throwToTrash();
                            return;
                        }
                        if (group) Desktop.moveMany(win.selectedKeys, c - ic.slot[0], r - ic.slot[1], win.cols, win.rows, win.slots);
                        else Desktop.move(ic.key, c, r, win.slots);
                        win.relayout();
                        ic.x = Qt.binding(() => ic.homeX + (ic.follows ? win.dragDX : 0));
                        ic.y = Qt.binding(() => ic.homeY + (ic.follows ? win.dragDY : 0));
                    }
                }
            }

            // ------------------------------------------------------------ los íconos
            DeskIcon {
                id: trashIc
                key: "\u0001papelera"
                path: "trash"
                title: "Papelera"
                iconName: Desktop.trashFull ? "user-trash-full" : "user-trash"
            }
            Repeater {
                model: Desktop.files
                DeskIcon {
                    id: f
                    required property string fileName
                    required property string filePath
                    required property bool fileIsDir
                    required property string fileSuffix
                    readonly property string ext: fileSuffix.toLowerCase()
                    key: fileName
                    path: filePath
                    isDesktopFile: !fileIsDir && ext === "desktop"
                    // los .desktop muestran el nombre y el ícono de la app
                    title: isDesktopFile ? (entry.name || fileName.replace(/\.desktop$/, "")) : fileName
                    iconName: fileIsDir ? "folder" : isDesktopFile ? entry.icon : Desktop.iconForSuffix(ext)
                    thumb: !fileIsDir && ["png", "jpg", "jpeg", "webp", "gif", "bmp"].includes(ext) ? "file://" + filePath : ""

                    QtObject {
                        id: entry
                        property string name: ""
                        property string icon: "application-x-executable"
                    }
                    FileView {
                        path: f.isDesktopFile ? f.filePath : ""
                        printErrors: false
                        onLoaded: {
                            const t = text();
                            const sec = t.split(/^\[/m).find(s => s.startsWith("Desktop Entry]")) ?? t;
                            const loc = Qt.locale().name;                 // p. ej. es_CL
                            const get = k => {
                                for (const key of [k + "[" + loc + "]", k + "[" + loc.split("_")[0] + "]", k]) {
                                    const m = sec.match(new RegExp("^" + key.replace(/[\[\]]/g, "\\$&") + "=(.*)$", "m"));
                                    if (m) return m[1].trim();
                                }
                                return "";
                            };
                            entry.name = get("Name");
                            entry.icon = get("Icon") || "application-x-executable";
                        }
                    }
                }
            }

            // ------------------------------------------------------------ widgets
            property bool clockPillPrompt: false
            property bool mediaPillPrompt: false      // mismo aviso para el widget «Música» y el reproductor de la isla
            Connections {
                target: rootScope
                function onAddWidgetRequested(type) { if (win.isPrimary) win.addWidget(type, 0.5, 0.2); }
            }
            readonly property var widgetTypes: [
                { type: "clock", i: "schedule", t: "Reloj" }, { type: "weather", i: "partly_cloudy_day", t: "Clima" },
                { type: "notes", i: "sticky_note_2", t: "Notas rápidas" }, { type: "sysmon", i: "monitoring", t: "Uso del PC" },
                { type: "battery", i: "battery_charging_full", t: "Batería y Bluetooth" },
                { type: "calendar", i: "calendar_month", t: "Calendario" }, { type: "media", i: "music_note", t: "Música" },
                { type: "apps", i: "apps", t: "Apps favoritas" },
                { type: "mascota", i: "pets", t: "Ranita viva" }
            ]
            function addWidget(type: string, x: real, y: real): void {
                const list = (Settings.appearance.desktopWidgets ?? []).slice();
                const hadClock = list.some(o => o.type === "clock");
                const hadMedia = list.some(o => o.type === "media");
                list.push({ id: type + Date.now(), type: type, x: Math.max(0, Math.min(1, x)), y: Math.max(0, Math.min(1, y)), text: "" });
                Settings.set("appearance", "desktopWidgets", list);
                if (type === "clock" && !hadClock && !Serp.on && Settings.layout.topBar.island)
                    win.clockPillPrompt = true;
                if (type === "media" && !hadMedia && !Serp.on && Settings.layout.topBar.island)
                    win.mediaPillPrompt = true;
            }
            function updateWidget(id: string, fields: var): void {
                const list = (Settings.appearance.desktopWidgets ?? []).map(o => o.id === id ? Object.assign({}, o, fields) : o);
                Settings.set("appearance", "desktopWidgets", list);
            }
            // ajustes del reloj: una tarjeta con controles directos (antes eran opciones que rotaban en el menú)
            property string clockEditId: ""
            readonly property var clockEdit: widgets.find(o => o.id === clockEditId) ?? null
            function clockOptions(it: var): var {
                return [{ i: "tune", t: "Ajustes del reloj…", f: () => { win.clockEditId = it.id; } }];
            }
            function removeWidget(id: string): void {
                const next = (Settings.appearance.desktopWidgets ?? []).filter(o => o.id !== id);
                Settings.set("appearance", "desktopWidgets", next);
                if (!next.some(o => o.type === "clock")) win.clockPillPrompt = false;
                if (!next.some(o => o.type === "media")) win.mediaPillPrompt = false;
            }
            // Un elemento por id: agregar, mover o quitar un widget solo toca ese (con el arreglo como modelo,
            // el Repeater recreaba todos y volvían a animarse). Solo en la pantalla principal: en las demás ni se
            // crean (sus relojes y consultas correrían dos veces).
            ListModel { id: widgetIds }
            // En el Modo Juego no existen: quedan detrás del juego y sus consultas (uso del PC, clima, música)
            // gastan memoria y procesador
            function syncWidgets(): void {
                const ids = win.isPrimary && !Shell.gameMode ? win.widgets.map(o => o.id) : [];
                for (let i = widgetIds.count - 1; i >= 0; i--)
                    if (ids.indexOf(widgetIds.get(i).wid) < 0) widgetIds.remove(i);
                const have = [];
                for (let i = 0; i < widgetIds.count; i++) have.push(widgetIds.get(i).wid);
                for (const id of ids) if (have.indexOf(id) < 0) widgetIds.append({ wid: id });
            }
            onWidgetsChanged: syncWidgets()
            Connections { target: Shell; function onGameModeChanged() { win.syncWidgets(); } }
            onIsPrimaryChanged: syncWidgets()
            Component.onCompleted: syncWidgets()
            Repeater {
                model: widgetIds
                DesktopWidget {
                    required property string wid
                    data_: win.widgets.find(o => o.id === wid) ?? ({ id: wid, type: "" })
                    area: win.contentItem
                    onMenu: (d, x, y) => win.openMenu("\u0004", d, x, y)
                    onRemoveRequested: id => win.removeWidget(id)
                }
            }

            // ------------------------------------------------------------ menú de clic derecho
            // ---- ajustes del reloj (clic derecho en el reloj → «Ajustes del reloj…»)
            MouseArea {
                anchors.fill: parent
                visible: !!win.clockEdit
                z: 99
                onClicked: win.clockEditId = ""
            }
            Card {
                id: clockCard
                visible: !!win.clockEdit
                z: 100
                width: 360
                implicitHeight: ccCol.implicitHeight + 32
                x: Math.max(8, Math.min(win.menuAt.x, win.width - width - 8))
                y: Math.max(8, Math.min(win.menuAt.y, win.height - height - Math.round(76 * Theme.dockScale) - 12))
                radius: Theme.radiusLarge
                color: Theme.alpha(Theme.surface, 0.97)
                border.width: 1; border.color: Theme.outlineVariant
                focus: visible
                Keys.onEscapePressed: win.clockEditId = ""
                MouseArea { anchors.fill: parent }
                component ClockRow: ColumnLayout {
                    property string label: ""
                    default property alias control: holder.data
                    Layout.fillWidth: true
                    spacing: 6
                    Txt { Layout.fillWidth: true; text: parent.label; color: Theme.fgMuted; font.pixelSize: Theme.textSmall; font.weight: Font.DemiBold; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
                    Item { id: holder; Layout.fillWidth: true; implicitHeight: childrenRect.height }
                }
                ColumnLayout {
                    id: ccCol
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                    anchors.margins: 16
                    spacing: 12
                    RowLayout {
                        Layout.fillWidth: true
                        Icon { text: "schedule"; size: 20; fill: 1; color: Theme.primary }
                        Txt { Layout.fillWidth: true; text: "Ajustes del reloj"; font.weight: Font.Bold; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
                        IconButton { icon: "close"; iconSize: 18; implicitWidth: 36; implicitHeight: 36; onClicked: win.clockEditId = "" }
                    }
                    ClockRow {
                        label: "Estilo"
                        Segmented {
                            options: [{ v: "bloqueo", t: "Bloqueo" }, { v: "fino", t: "Fino" }]
                            value: win.clockEdit?.style ?? "bloqueo"
                            onPicked: v => win.updateWidget(win.clockEditId, { style: v })
                        }
                    }
                    ClockRow {
                        label: "Tamaño"
                        Segmented {
                            options: [{ v: "s", t: "S" }, { v: "m", t: "M" }, { v: "l", t: "L" }, { v: "xl", t: "XL" }]
                            value: win.clockEdit?.size ?? "m"
                            onPicked: v => win.updateWidget(win.clockEditId, { size: v })
                        }
                    }
                    ClockRow {
                        label: "Letra"
                        Segmented {
                            options: [{ v: "", t: "Moderna" }, { v: "mono", t: "Mono" }, { v: "clasica", t: "Clásica" }]
                            value: win.clockEdit?.font ?? ""
                            onPicked: v => win.updateWidget(win.clockEditId, { font: v })
                        }
                    }
                    ClockRow {
                        label: "Color de la hora"
                        Segmented {
                            options: [{ v: "accent", t: "Acento" }, { v: "white", t: "Blanco" }]
                            value: win.clockEdit?.color ?? "accent"
                            onPicked: v => win.updateWidget(win.clockEditId, { color: v })
                        }
                    }
                    ClockRow {
                        label: "Fecha"
                        Segmented {
                            options: [{ v: true, t: "Mostrar" }, { v: false, t: "Ocultar" }]
                            value: win.clockEdit?.showDate ?? true
                            onPicked: v => win.updateWidget(win.clockEditId, { showDate: v })
                        }
                    }
                }
            }

            Rectangle {
                id: menu
                visible: win.menuFor !== ""
                // abajo queda el dock: si el menú no cabe bajo el clic, se abre hacia arriba
                readonly property int bottomGap: Settings.layout.style !== "single" && Settings.dock.position !== "top"
                                                 ? Math.round(76 * Theme.dockScale) + 12 : 8
                x: Math.max(8, Math.min(win.menuAt.x, win.width - width - 8))
                y: {
                    const limit = win.height - bottomGap;
                    const down = win.menuAt.y, up = win.menuAt.y - height;
                    return Math.max(8, down + height <= limit ? down : (up >= 8 ? up : limit - height));
                }
                width: 230
                height: col.implicitHeight + 12
                radius: Theme.radius
                color: Theme.alpha(Theme.surface, 0.97)
                border.width: 1; border.color: Theme.outlineVariant
                z: 100
                readonly property bool onTrash: win.menuFor === "\u0001papelera"
                readonly property bool onEmpty: win.menuFor === "\u0002"
                // "\u0003": widgets para agregar · "\u0004": un widget · "\u0005": varios íconos seleccionados
                readonly property var items: win.menuFor === "\u0003" ? win.widgetTypes.map(o => ({ i: o.i, t: "Agregar " + o.t.toLowerCase(),
                            f: () => win.addWidget(o.type, win.menuAt.x / Math.max(1, win.width - 260), win.menuAt.y / Math.max(1, win.height - 200)) }))
                            .concat([{ i: "arrow_back", t: "Volver", f: () => win.openMenu("\u0002", null, win.menuAt.x, win.menuAt.y), keep: true }])
                    : win.menuFor === "\u0005" ? [
                        { i: "open_in_new", t: "Abrir " + win.selectedFiles().length + " elementos", f: () => win.openSelected() },
                        { i: "delete", t: "Mover " + win.selectedFiles().length + " a la papelera", f: () => win.trashSelected(), danger: true },
                    ] : win.menuFor === "\u0004" ? (
                        (win.menuItem && win.menuItem.type === "clock" && !Serp.on && Settings.layout.topBar.island ? [{
                            i: Settings.appearance.hideTopClockWithWidget ? "visibility" : "visibility_off",
                            t: Settings.appearance.hideTopClockWithWidget ? "Mostrar reloj superior" : "Ocultar reloj superior",
                            f: () => Settings.set("appearance", "hideTopClockWithWidget", !Settings.appearance.hideTopClockWithWidget)
                        }] : []).concat(win.menuItem && win.menuItem.type === "media" && !Serp.on && Settings.layout.topBar.island ? [{
                            i: Settings.appearance.hideTopMediaWithWidget ? "visibility" : "visibility_off",
                            t: Settings.appearance.hideTopMediaWithWidget ? "Mostrar la música arriba" : "Ocultar la música de arriba",
                            f: () => Settings.set("appearance", "hideTopMediaWithWidget", !Settings.appearance.hideTopMediaWithWidget)
                        }] : []).concat(win.menuItem && win.menuItem.type === "clock" ? win.clockOptions(win.menuItem) : []).concat(
                            // fijado: no se mueve ni cambia de tamaño sin querer
                            win.menuItem ? [{
                                i: win.menuItem.pinned ? "keep_off" : "keep",
                                t: win.menuItem.pinned ? "Desfijar widget" : "Fijar widget",
                                f: () => win.updateWidget(win.menuItem.id, { pinned: !win.menuItem.pinned })
                            }] : []).concat(win.menuItem && !win.menuItem.pinned && (win.menuItem.zoom ?? 1) !== 1 ? [{
                                i: "fit_screen", t: "Tamaño original", f: () => win.updateWidget(win.menuItem.id, { zoom: 1 })
                            }] : []).concat([
                            { i: "close", t: "Quitar widget", f: () => win.removeWidget(win.menuItem.id), danger: true },
                        ])
                    ) : onEmpty ? [
                        { i: "widgets", t: "Widgets", f: () => win.openMenu("\u0003", null, win.menuAt.x, win.menuAt.y), keep: true },
                        { i: "create_new_folder", t: "Nueva carpeta", f: () => Desktop.newFolder() },
                        { i: "folder_open", t: "Abrir la carpeta Escritorio", f: () => Desktop.open(Desktop.dir, false) },
                        { i: "wallpaper", t: "Cambiar fondo de pantalla", f: () => Shell.toggleWallpapers() },
                        { i: "palette", t: "Personalizar", f: () => Shell.personalize() },
                    ] : onTrash ? [
                        { i: "open_in_new", t: "Abrir", f: () => Desktop.open("trash", false) },
                        { i: "delete_forever", t: "Vaciar la papelera", f: () => Desktop.emptyTrash(), danger: true },
                    ] : [
                        { i: "open_in_new", t: "Abrir", f: () => Desktop.open(win.menuItem.path, win.menuItem.isDesktopFile) },
                        { i: "folder_open", t: "Mostrar en Archivos", f: () => Desktop.showInFiles(win.menuItem.path) },
                        { i: "delete", t: "Mover a la papelera", f: () => win.menuItem.throwToTrash(), danger: true },
                    ]
                Column {
                    id: col
                    x: 6; y: 6; width: parent.width - 12
                    Repeater {
                        model: menu.items
                        Rectangle {
                            id: row
                            required property var modelData
                            width: col.width; height: 38; radius: Theme.radiusSmall
                            color: rowArea.containsMouse ? Theme.surfaceHigh : "transparent"
                            Icon { x: 12; anchors.verticalCenter: parent.verticalCenter; text: row.modelData.i; size: 19
                                   color: row.modelData.danger ? Theme.error : Theme.fgMuted }
                            Txt { x: 42; width: parent.width - 50; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
                                  anchors.verticalCenter: parent.verticalCenter; text: row.modelData.t
                                  color: row.modelData.danger ? Theme.error : Theme.fg }
                            MouseArea {
                                id: rowArea
                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                // «Widgets» y «Volver» cambian el contenido del menú sin cerrarlo
                                // la acción corre antes de cerrar: cerrar pone menuItem en null y las acciones lo leen
                                onClicked: { const d = row.modelData; d.f(); if (!d.keep) win.closeMenu(); }
                            }
                        }
                    }
                }
            }

            // ------------------------------------------------- diálogo opcional al agregar el reloj o la música
            readonly property bool pillPrompt: clockPillPrompt || mediaPillPrompt
            readonly property bool mediaAsk: !clockPillPrompt && mediaPillPrompt
            function answerPrompt(hide: bool): void {
                Settings.set("appearance", mediaAsk ? "hideTopMediaWithWidget" : "hideTopClockWithWidget", hide);
                if (mediaAsk) mediaPillPrompt = false;
                else clockPillPrompt = false;
            }
            function dismissPrompt(): void {
                if (mediaAsk) mediaPillPrompt = false;
                else clockPillPrompt = false;
            }
            MouseArea {
                anchors.fill: parent
                visible: win.isPrimary && win.pillPrompt
                z: 110
                onClicked: win.dismissPrompt()
            }
            Card {
                id: clockPromptCard
                visible: win.isPrimary && win.pillPrompt
                z: 120
                anchors.horizontalCenter: parent.horizontalCenter
                y: Math.round(parent.height * 0.46)
                width: Math.min(450, parent.width - 40)
                height: promptCol.implicitHeight + 40
                radius: Theme.radiusLarge
                color: Atomic.on ? "transparent" : Theme.alpha(Theme.surface, 0.97)
                focus: visible
                Keys.onEscapePressed: win.dismissPrompt()

                Column {
                    id: promptCol
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
                    spacing: 12

                    Row {
                        spacing: 12
                        Rectangle {
                            width: 38; height: 38; radius: 19
                            color: Theme.alpha(Theme.primary, 0.18)
                            border.width: 1; border.color: Theme.alpha(Theme.primary, 0.4)
                            Icon { anchors.centerIn: parent; text: win.mediaAsk ? "music_note" : "schedule"; size: 20; color: Theme.primary }
                        }
                        Txt {
                            anchors.verticalCenter: parent.verticalCenter
                            width: promptCol.width - 50
                            elide: Text.ElideRight
                            verticalAlignment: Text.AlignVCenter
                            text: win.mediaAsk ? "Música en el escritorio" : "Reloj superior en el escritorio"
                            font.pixelSize: Theme.textLarge; font.weight: Font.Bold; color: Theme.fg
                        }
                    }

                    Txt {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        maximumLineCount: 4
                        elide: Text.ElideRight
                        color: Theme.fgMuted
                        font.pixelSize: Theme.textNormal
                        text: win.mediaAsk
                              ? "¿Deseas ocultar el reproductor de la píldora superior mientras el widget esté visible en el escritorio? Con una ventana abierta, la música vuelve a aparecer arriba."
                              : "¿Deseas ocultar el reloj de la barra superior mientras el widget esté visible en el escritorio? El panel de rendimiento, clima y widgets seguirá accesible desde la barra superior."
                    }

                    Row {
                        anchors.right: parent.right
                        spacing: 8
                        Rectangle {
                            width: keepTxt.implicitWidth + 28; height: 38; radius: 19
                            color: Atomic.on ? Theme.alpha(Theme.veil, keepMa.containsMouse ? 0.16 : 0.08)
                                 : (keepMa.containsMouse ? Theme.surfaceHighest : Theme.surfaceHigh)
                            border.width: 1; border.color: Theme.alpha(Theme.fg, 0.16)
                            Txt { id: keepTxt; anchors.centerIn: parent; text: "Mantener visible"; font.weight: Font.DemiBold; color: Theme.fg }
                            MouseArea {
                                id: keepMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: win.answerPrompt(false)
                            }
                        }
                        Rectangle {
                            width: hideTxt.implicitWidth + 28; height: 38; radius: 19
                            color: hideMa.containsMouse ? Theme.brandViolet : Theme.primary
                            Txt { id: hideTxt; anchors.centerIn: parent; text: win.mediaAsk ? "Ocultar reproductor" : "Ocultar reloj superior"; font.weight: Font.Bold; color: Theme.primaryFg }
                            MouseArea {
                                id: hideMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: win.answerPrompt(true)
                            }
                        }
                    }
                }
            }
        }
    }
}
