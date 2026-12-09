import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.components

// Ranitax Store v2: ventana nativa Qt 6 / QML en LazyLoader (0 MB RAM cerrada).
// Consume el contrato TSV de `ribbit tienda` y reutiliza `Updates.qml` para actualizaciones.
Scope {
    LazyLoader {
        active: Shell.storeOpen
        onActiveChanged: if (!active) Qt.callLater(gc)

        FloatingWindow {
            id: win
            // Al cerrar la ventana no deben quedar procesos vivos: se corta cualquier acción en
            // curso (running = false envía SIGTERM; pacman suelta su db.lck y flatpak aborta limpio)
            // además de las lecturas de catálogo/detalle/refresco.
            Component.onDestruction: {
                if (opProc.running) opProc.running = false;
                if (catalogProc.running) catalogProc.running = false;
                if (colProc.running) colProc.running = false;
                if (detailProc.running) detailProc.running = false;
                if (refreshProc.running) refreshProc.running = false;
                Qt.callLater(gc);
            }

            title: "Ranitax Store"
            readonly property var activeScr: screen ?? Wm.screen
            readonly property int availW: (activeScr?.width ?? 1280) - 64
            readonly property int availH: (activeScr?.height ?? 800) - 160
            // abre a ~3/4 de la pantalla (no la tapa entera) y nunca más alta que el área útil entre barra y dock
            implicitWidth: Math.min(1080, Math.max(720, Math.round(availW * 0.72)))
            implicitHeight: Math.min(720, Math.max(480, Math.round(availH * 0.82)))
            minimumSize: Qt.size(Math.min(720, implicitWidth), Math.min(480, implicitHeight))
            maximumSize: Qt.size(Math.max(minimumSize.width, Math.min(1440, availW)), Math.max(minimumSize.height, availH))
            // cristal: lateral translúcido (Hyprland desenfoca el fondo) y panel de contenido casi sólido
            color: Atomic.on ? Theme.alpha(Theme.surface, 0.55) : Theme.surface
            visible: true
            onVisibleChanged: if (!visible) Shell.storeOpen = false
            Rectangle {
                visible: Atomic.on
                z: -1
                anchors { top: parent.top; bottom: parent.bottom; right: parent.right }
                width: parent.width - 215
                color: Theme.alpha(Theme.surface, 0.9)
            }

            // ------------------------------------------------ estado del catálogo
            property string section: "inicio"       // inicio | juegos | internet | multimedia | trabajo | sistema | instaladas | actualizaciones
            property string sourceFilter: "todos"   // todos | flatpak | repo
            property string query: ""
            property string activeQuery: ""

            property var catalog: []                // [{ origen, id, nombre, resumen, categoria, instalada, destacada, icono }]
            property var catalogNotices: []
            property bool catalogBusy: false
            property string catalogErr: ""
            property bool refreshBusy: false

            // ------------------------------------------------ conexión (NetworkManager)
            // Sin internet se dice eso, en vez de «no está en los repositorios» o una búsqueda vacía.
            property bool online: true
            readonly property string offlineText: "Sin conexión a internet — Conéctate a una red para buscar o instalar aplicaciones."
            Process {
                id: netCheck
                command: ["sh", "-c", "command -v nmcli >/dev/null || { echo full; exit 0; }; timeout 8 nmcli -t networking connectivity check 2>/dev/null || echo full"]
                stdout: StdioCollector {
                    onStreamFinished: {
                        const st = text.trim().toLowerCase();
                        win.online = !(st === "none" || st === "limited" || st === "portal");
                    }
                }
            }
            function checkNet(): void { if (!netCheck.running) netCheck.running = true; }
            Timer { interval: 45000; repeat: true; running: win.visible; triggeredOnStart: true; onTriggered: win.checkNet() }
            Connections { target: Net; function onOnlineChanged() { win.checkNet(); } }
            onActiveQueryChanged: checkNet()

            property var selectedApp: null
            property var detailFields: ({})
            property bool detailBusy: false
            property string detailErr: ""
            property bool confirmUninstall: false

            // ------------------------------------------------ acción en progreso
            property bool opBusy: false
            property string opAppId: ""
            property string opAppName: ""
            property string opAction: ""            // instalar | desinstalar
            property string opStatus: "idle"        // idle | running | ok | err | cancelled
            property string opStepKey: ""           // preparar | descargar | instalar | fin
            property string opStepText: ""
            property string opFinalText: ""
            property var opWarnings: []
            property var opLogs: []

            readonly property real opProgress: {
                if (opStatus === "ok" || opStepKey === "fin") return 1.0;
                const map = { preparar: 0.25, descargar: 0.60, instalar: 0.86 };
                return map[opStepKey] ?? (opBusy ? 0.12 : 0.0);
            }

            readonly property int installedCount: catalog.filter(a => a.instalada).length

            readonly property var featuredApps: {
                const list = catalog.filter(a => a.destacada && (sourceFilter === "todos" || a.origen === sourceFilter));
                return list.slice(0, 6);
            }

            // colecciones curadas de la portada (ribbit tienda colecciones): [{clave, titulo, ids:[...]}]
            property var collections: []
            // colección elegida en Inicio ("" = ninguna); filtra la rejilla por sus ids, en su orden
            property string collection: ""
            readonly property var collectionIds: {
                if (collection === "") return null;
                const c = collections.find(x => x.clave === collection);
                return c ? c.ids : [];
            }

            // minúsculas y sin tildes: «musica» encuentra «Música», «diseno» encuentra «Diseño»
            function fold(t: string): string {
                return (t || "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
            }
            readonly property var filteredApps: {
                const q = fold(activeQuery.trim());
                const words = q ? q.split(/\s+/) : [];
                const sec = section;
                const sf = sourceFilter;
                const out = [];
                for (let i = 0; i < catalog.length; i++) {
                    const a = catalog[i];
                    if (sf !== "todos" && a.origen !== sf) continue;
                    if (sec === "instaladas") {
                        if (!a.instalada) continue;
                    } else if (sec !== "inicio" && sec !== "actualizaciones") {
                        if (a.categoria !== sec) continue;
                    }
                    if (words.length > 0) {
                        const hay = a._q;
                        let ok = true;
                        for (let j = 0; j < words.length; j++) {
                            if (!hay.includes(words[j])) { ok = false; break; }
                        }
                        if (!ok) continue;
                    }
                    out.push(a);
                }
                if (sec === "inicio" && words.length === 0) {
                    // colección elegida: solo sus apps, en el orden de la colección
                    if (collectionIds !== null) {
                        const byId = {};
                        for (const a of out) byId[a.id] = a;
                        return collectionIds.map(id => byId[id]).filter(a => a !== undefined);
                    }
                    // las del banner de Destacados no se repiten en la lista
                    const shown = featuredApps.slice(0, 3).map(a => a.origen + "/" + a.id);
                    for (let i = out.length - 1; i >= 0; i--)
                        if (shown.includes(out[i].origen + "/" + out[i].id)) out.splice(i, 1);
                    out.sort((a, b) => (b.destacada - a.destacada) || (b.instalada - a.instalada) || a.nombre.localeCompare(b.nombre));
                }
                // al buscar, primero las que empiezan con lo escrito, luego las que lo tienen en el nombre
                if (words.length > 0) {
                    const rank = a => a._n.startsWith(q) ? 0 : a._n.includes(words[0]) ? 1 : 2;
                    out.sort((a, b) => (rank(a) - rank(b)) || (b.instalada - a.instalada) || a.nombre.localeCompare(b.nombre));
                }
                return out;
            }

            readonly property var navTop: [
                { id: "inicio", t: "Inicio", i: "home" },
                { id: "juegos", t: "Juegos", i: "sports_esports" },
                { id: "internet", t: "Internet", i: "language" },
                { id: "multimedia", t: "Multimedia", i: "play_circle" },
                { id: "trabajo", t: "Trabajo", i: "work" },
                { id: "sistema", t: "Sistema", i: "build" }
            ]

            function originLabel(o: string): string {
                return o === "flatpak" ? "Flatpak" : "Repo";
            }

            function loadCatalog(): void {
                if (catalogBusy) return;
                catalogBusy = true;
                catalogErr = "";
                catalogProc.running = true;
                if (!colProc.running) colProc.running = true;
            }

            function refreshAppStream(): void {
                if (refreshBusy || catalogBusy) return;
                if (!online) { catalogErr = offlineText; checkNet(); return; }
                refreshBusy = true;
                refreshProc.running = true;
            }

            function openDetail(app): void {
                selectedApp = app;
                detailFields = ({});
                detailErr = "";
                confirmUninstall = false;
                if (!app) return;
                detailBusy = true;
                detailProc.command = ["ribbit", "tienda", "detalle", app.origen, app.id, "--tsv"];
                detailProc.running = true;
            }

            // Abre una app instalada: su .desktop (repo o Flatpak) y, si aún no aparece, flatpak run
            function launchApp(app): void {
                if (!app) return;
                const e = Apps.lookup(app.id) ?? DesktopEntries.byId(app.id) ?? DesktopEntries.heuristicLookup(app.id)
                          ?? DesktopEntries.heuristicLookup(app.nombre || "");
                if (e) Apps.launch(e);
                else if (app.origen === "flatpak") Quickshell.execDetached(["flatpak", "run", app.id]);
                else Quickshell.execDetached(["gtk-launch", app.id]);
            }
            // Tras instalar o desinstalar: el lanzador y el dock vuelven a leer las apps (.desktop nuevos de Flatpak/repo)
            function refreshLauncher(): void {
                Quickshell.execDetached(["sh", "-c", "update-desktop-database -q ~/.local/share/applications 2>/dev/null; "
                    + "touch ~/.local/share/applications 2>/dev/null; true"]);
                Apps.reload();
            }

            function sanitizeLog(s: string): string {
                return String(s || "").replace(/\x1b\[[0-9;?]*[ -/]*[@-~]/g, "").replace(/[\x00-\x08\x0b-\x1f\x7f]/g, "");
            }

            function appendOpLog(line: string): void {
                const clean = sanitizeLog(line);
                if (!clean) return;
                const next = opLogs.concat([clean]);
                opLogs = next.length > 160 ? next.slice(next.length - 160) : next;
            }

            function handleOpLine(raw: string): void {
                const line = sanitizeLog((raw || "").replace(/\r$/, ""));
                if (!line) return;
                const p = line.split("\t");
                if (p[0] === "paso") {
                    opStepKey = p[1] ?? "";
                    opStepText = p.slice(2).join("\t") || opStepKey;
                    appendOpLog("› " + opStepText);
                } else if (p[0] === "log") {
                    const msg = p.slice(1).join("\t");
                    if (msg) appendOpLog(msg);
                } else if (p[0] === "aviso") {
                    const msg = p.slice(1).join("\t");
                    if (msg) {
                        opWarnings = opWarnings.concat([msg]);
                        appendOpLog("Aviso: " + msg);
                    }
                } else if (p[0] === "fin") {
                    opStatus = p[1] === "ok" ? "ok" : "err";
                    opStepKey = "fin";
                    const msg = p.slice(2).join("\t");
                    if (msg) {
                        opStepText = msg;
                        opFinalText = msg;
                        appendOpLog(msg);
                    }
                } else {
                    appendOpLog(line);
                }
            }

            function runAppAction(app, action: string): void {
                if (opBusy || !app) return;
                if (action === "instalar" && !online) {
                    opAppId = app.id;
                    opAppName = app.nombre || app.id;
                    opAction = action;
                    opStatus = "err";
                    opStepKey = "";
                    opStepText = offlineText;
                    opFinalText = offlineText;
                    checkNet();
                    return;
                }
                if (!/^[A-Za-z0-9][A-Za-z0-9._+-]*$/.test(app.id || "")) {
                    opStatus = "err";
                    opFinalText = "Identificador de paquete inválido.";
                    return;
                }
                confirmUninstall = false;
                opAppId = app.id;
                opAppName = app.nombre || app.id;
                opAction = action;
                opWarnings = [];
                opLogs = [];
                opStepKey = "preparar";
                opStepText = app.origen === "repo" ? "Solicitando autorización…" : "Preparando…";
                opFinalText = "";
                opStatus = "running";
                opBusy = true;
                opProc.command = app.origen === "repo"
                    ? ["pkexec", "ribbit", "tienda", action, "repo", app.id, "--progreso"]
                    : ["ribbit", "tienda", action, "flatpak", app.id, "--progreso"];
                opProc.running = true;
            }

            Component.onCompleted: { loadCatalog(); takeShellQuery(); }

            Timer {
                id: searchTimer
                interval: 120
                onTriggered: win.activeQuery = win.query
            }

            Shortcut {
                sequence: "Ctrl+F"
                onActivated: {
                    if (win.section === "actualizaciones") win.section = "inicio";
                    win.selectedApp = null;
                    searchInput.forceActiveFocus();
                    searchInput.selectAll();
                }
            }
            Shortcut {
                sequence: "Alt+Left"
                onActivated: if (win.selectedApp) win.selectedApp = null
            }
            Shortcut {
                sequence: "Escape"
                onActivated: {
                    if (win.confirmUninstall) win.confirmUninstall = false;
                    else if (win.selectedApp) win.selectedApp = null;
                    else if (win.query !== "") { win.query = ""; win.activeQuery = ""; }
                    else Shell.storeOpen = false;
                }
            }

            // búsqueda que deja el lanzador («Buscar «x» en Ranitax Store»)
            function takeShellQuery(): void {
                if (!Shell.storeQuery) return;
                section = "inicio";
                selectedApp = null;
                query = Shell.storeQuery;
                activeQuery = query;
                Shell.storeQuery = "";
            }
            Connections {
                target: Shell
                function onStoreQueryChanged() { win.takeShellQuery(); }
            }

            IpcHandler {
                target: "store"
                function section(s: string): void {
                    win.selectedApp = null;
                    win.section = s || "inicio";
                }
                function search(q: string): void {
                    win.selectedApp = null;
                    win.query = q || "";
                    win.activeQuery = win.query;
                }
                function reload(): void { win.loadCatalog(); }
            }

            // ------------------------------------------------ procesos ribbit tienda
            Process {
                id: catalogProc
                command: ["ribbit", "tienda", "catalogo", "--tsv"]
                stdout: StdioCollector {
                    onStreamFinished: {
                        const lines = text.split(/\r?\n/);
                        const apps = [];
                        const notices = [];
                        for (let i = 0; i < lines.length; i++) {
                            const line = lines[i];
                            if (!line) continue;
                            const p = line.split("\t");
                            if (p[0] === "app" && p.length >= 9) {
                                const nombre = p[3] || p[2];
                                apps.push({
                                    origen: p[1],
                                    id: p[2],
                                    nombre: nombre,
                                    resumen: p[4] || "",
                                    categoria: p[5] || "otros",
                                    instalada: p[6] === "1",
                                    destacada: p[7] === "1",
                                    icono: p[8] || "",
                                    // claves de búsqueda calculadas una vez (antes se armaban en cada tecla
                                    // para las ~3000 apps de Flathub)
                                    _n: win.fold(nombre),
                                    _q: win.fold(nombre + " " + p[2] + " " + (p[4] || ""))
                                });
                            } else if (p[0] === "aviso" && p.length >= 2) {
                                notices.push(p.slice(1).join("\t"));
                            }
                        }
                        win.catalog = apps;
                        win.catalogNotices = notices;
                        if (win.selectedApp) {
                            const match = apps.find(a => a.origen === win.selectedApp.origen && a.id === win.selectedApp.id);
                            if (match) win.selectedApp = match;
                        }
                    }
                }
                stderr: StdioCollector {
                    onStreamFinished: {
                        const e = text.trim();
                        if (e && win.catalog.length === 0) win.catalogErr = e;
                    }
                }
                onExited: (code) => {
                    win.catalogBusy = false;
                    if (code !== 0 && win.catalog.length === 0 && !win.catalogErr)
                        win.catalogErr = "No se pudo cargar el catálogo de ribbit tienda.";
                }
            }

            // colecciones curadas de la portada (líneas «coleccion<TAB>clave<TAB>título<TAB>id,id,…»)
            Process {
                id: colProc
                command: ["ribbit", "tienda", "colecciones", "--tsv"]
                stdout: StdioCollector {
                    onStreamFinished: {
                        const cols = [];
                        const lines = text.split(/\r?\n/);
                        for (let i = 0; i < lines.length; i++) {
                            const p = lines[i].split("\t");
                            if (p[0] === "coleccion" && p.length >= 4 && p[3])
                                cols.push({ clave: p[1], titulo: p[2], ids: p[3].split(",").filter(x => x) });
                        }
                        win.collections = cols;
                    }
                }
            }

            Process {
                id: refreshProc
                command: ["ribbit", "tienda", "actualizar"]
                onExited: () => {
                    win.refreshBusy = false;
                    win.loadCatalog();
                }
            }

            Process {
                id: detailProc
                stdout: StdioCollector {
                    onStreamFinished: {
                        const map = ({});
                        const lines = text.split(/\r?\n/);
                        for (let i = 0; i < lines.length; i++) {
                            const line = lines[i];
                            if (!line) continue;
                            const p = line.split("\t");
                            if (p[0] === "campo" && p.length >= 3) {
                                const k = p[1];
                                let v = p.slice(2).join("\t");
                                if (k === "descripcion") v = v.replace(/\\n/g, "\n");
                                map[k] = v;
                            }
                        }
                        win.detailFields = map;
                    }
                }
                stderr: StdioCollector {
                    onStreamFinished: {
                        const e = text.trim();
                        if (e) win.detailErr = e;
                    }
                }
                onExited: (code) => {
                    win.detailBusy = false;
                    if (code !== 0 && !win.detailErr && Object.keys(win.detailFields).length === 0)
                        win.detailErr = "No se pudieron leer los detalles de esta aplicación.";
                }
            }

            Process {
                id: opProc
                stdout: SplitParser { onRead: line => win.handleOpLine(line) }
                stderr: SplitParser {
                    onRead: line => {
                        const t = (line || "").trim();
                        if (t) win.appendOpLog(t);
                    }
                }
                onExited: (code) => {
                    win.opBusy = false;
                    if (code === 126 || code === 127) {
                        win.opStatus = "cancelled";
                        win.opStepText = "Autorización cancelada";
                        win.opFinalText = "Cancelado: no se aplicaron cambios.";
                    } else if (win.opStatus === "running") {
                        if (code === 0) {
                            win.opStatus = "ok";
                            win.opStepKey = "fin";
                            win.opFinalText = win.opAction === "instalar" ? "Instalado correctamente" : "Desinstalado correctamente";
                        } else {
                            win.opStatus = "err";
                            win.opFinalText = "La operación terminó con error (código " + code + ").";
                        }
                    }
                    if (code === 0) {
                        if (win.opAction === "instalar" && win.selectedApp && win.selectedApp.id === win.opAppId)
                            win.selectedApp = Object.assign({}, win.selectedApp, { instalada: true });
                        win.loadCatalog();
                        win.refreshLauncher();
                        Updates.check();
                    }
                }
            }

            // ------------------------------------------------ layout principal
            RowLayout {
                anchors.fill: parent
                spacing: 0

                // Barra lateral compacta
                Rectangle {
                    Layout.fillHeight: true
                    Layout.preferredWidth: 214
                    color: Atomic.on ? Theme.alpha(Theme.veil, Theme.dark ? 0.04 : 0.03) : Theme.surfaceContainer

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 6

                        // cerrar / minimizar / maximizar a la izquierda (Personalizar → Ventanas). Hyprbars no le pone
                        // barra a las ventanas del shell (clase org.quickshell): los botones van dentro, como en Personalizar
                        WindowControls {
                            visible: Settings.windows.buttonsLeft
                            Layout.bottomMargin: 8
                            title: win.title
                            onClose: Shell.storeOpen = false
                        }

                        // Identidad Ranitax Store
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.bottomMargin: 8
                            spacing: 10
                            AppIcon { name: "ranitax-store"; size: 30 }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                Txt { text: "Ranitax Store"; font.weight: Font.Bold; font.pixelSize: Theme.textNormal + 1; color: Theme.primaryContainerFg }
                                Txt { text: "Flathub y Repo"; font.pixelSize: Theme.textSmall - 1; color: Theme.fgMuted }
                            }
                        }

                        // Categorías principales
                        Repeater {
                            model: win.navTop
                            Rectangle {
                                id: navItem
                                required property var modelData
                                readonly property bool active: win.section === modelData.id && !win.selectedApp
                                Layout.fillWidth: true
                                implicitHeight: 38
                                radius: Theme.radiusSmall
                                color: active ? Theme.primaryContainer
                                     : navArea.containsMouse ? Theme.surfaceHigh : "transparent"
                                Behavior on color { ColorAnimation { duration: Theme.animFast } }
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12; anchors.rightMargin: 10
                                    spacing: 10
                                    Icon { text: navItem.modelData.i; size: 18; fill: navItem.active ? 1 : 0; color: navItem.active ? Theme.primaryContainerFg : Theme.fgMuted }
                                    Txt { Layout.fillWidth: true; text: navItem.modelData.t; font.weight: navItem.active ? Font.Bold : Font.Medium; color: navItem.active ? Theme.primaryContainerFg : Theme.fg }
                                }
                                MouseArea {
                                    id: navArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { win.selectedApp = null; win.section = navItem.modelData.id; }
                                }
                            }
                        }

                        // Separador
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.topMargin: 6; Layout.bottomMargin: 6
                            implicitHeight: 1
                            color: Theme.outlineVariant
                        }

                        // Instaladas
                        Rectangle {
                            id: instNav
                            readonly property bool active: win.section === "instaladas" && !win.selectedApp
                            Layout.fillWidth: true
                            implicitHeight: 38
                            radius: Theme.radiusSmall
                            color: active ? Theme.primaryContainer
                                 : instArea.containsMouse ? Theme.surfaceHigh : "transparent"
                            Behavior on color { ColorAnimation { duration: Theme.animFast } }
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12; anchors.rightMargin: 10
                                spacing: 10
                                Icon { text: "inventory_2"; size: 18; fill: instNav.active ? 1 : 0; color: instNav.active ? Theme.primaryContainerFg : Theme.fgMuted }
                                Txt { Layout.fillWidth: true; text: "Instaladas"; font.weight: instNav.active ? Font.Bold : Font.Medium; color: instNav.active ? Theme.primaryContainerFg : Theme.fg }
                                Rectangle {
                                    visible: win.installedCount > 0
                                    implicitWidth: icTxt.implicitWidth + 12; implicitHeight: 20; radius: 10
                                    color: instNav.active ? Theme.alpha(Theme.primaryContainerFg, 0.2) : Theme.surfaceHigh
                                    Txt { id: icTxt; anchors.centerIn: parent; text: win.installedCount; font.pixelSize: Theme.textSmall - 1; font.weight: Font.Bold; color: instNav.active ? Theme.primaryContainerFg : Theme.fgMuted }
                                }
                            }
                            MouseArea {
                                id: instArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { win.selectedApp = null; win.section = "instaladas"; }
                            }
                        }

                        // Actualizaciones (con badge de Updates.count)
                        Rectangle {
                            id: updNav
                            readonly property bool active: win.section === "actualizaciones" && !win.selectedApp
                            Layout.fillWidth: true
                            implicitHeight: 38
                            radius: Theme.radiusSmall
                            color: active ? Theme.primaryContainer
                                 : updNavArea.containsMouse ? Theme.surfaceHigh : "transparent"
                            Behavior on color { ColorAnimation { duration: Theme.animFast } }
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12; anchors.rightMargin: 10
                                spacing: 10
                                Icon { text: "system_update_alt"; size: 18; fill: updNav.active ? 1 : 0; color: updNav.active ? Theme.primaryContainerFg : Theme.fgMuted }
                                Txt { Layout.fillWidth: true; text: "Actualizaciones"; font.weight: updNav.active ? Font.Bold : Font.Medium; color: updNav.active ? Theme.primaryContainerFg : Theme.fg }
                                Rectangle {
                                    visible: Updates.count > 0
                                    implicitWidth: ucTxt.implicitWidth + 12; implicitHeight: 20; radius: 10
                                    color: Theme.primary
                                    Txt { id: ucTxt; anchors.centerIn: parent; text: Updates.count; font.pixelSize: Theme.textSmall - 1; font.weight: Font.Bold; color: Theme.primaryFg }
                                }
                            }
                            MouseArea {
                                id: updNavArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { win.selectedApp = null; win.section = "actualizaciones"; }
                            }
                        }

                        Item { Layout.fillHeight: true }

                        // Botón compacto para refrescar catálogo local
                        PillButton {
                            Layout.fillWidth: true
                            icon: "refresh"
                            text: win.refreshBusy ? "Actualizando…" : "Actualizar catálogo"
                            enabled_: !win.refreshBusy && !win.catalogBusy
                            onClicked: win.refreshAppStream()
                        }
                    }
                }

                // Separador vertical
                Rectangle {
                    Layout.fillHeight: true
                    implicitWidth: 1
                    color: Atomic.on ? Theme.glassRim : Theme.outlineVariant
                }

                // Panel derecho principal
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: 20
                    spacing: 14

                    // botones de ventana a la derecha (si no van a la izquierda, en la barra lateral)
                    WindowControls {
                        visible: !Settings.windows.buttonsLeft
                        Layout.alignment: Qt.AlignRight
                        Layout.topMargin: -6
                        title: win.title
                        onClose: Shell.storeOpen = false
                    }

                    // Buscador (Ctrl+F) y filtros de origen
                    RowLayout {
                        visible: !win.selectedApp && win.section !== "actualizaciones"
                        Layout.fillWidth: true
                        spacing: 12

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 42
                            radius: 21
                            color: Theme.surfaceContainer
                            border.width: searchInput.activeFocus ? 2 : 1
                            border.color: searchInput.activeFocus ? Theme.primary : Theme.outlineVariant

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 14; anchors.rightMargin: 10
                                spacing: 8
                                Icon { text: "search"; size: 19; color: Theme.fgMuted }
                                TextInput {
                                    id: searchInput
                                    Layout.fillWidth: true
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: Theme.fg
                                    font.family: Theme.font
                                    font.pixelSize: Theme.textNormal
                                    clip: true
                                    text: win.query
                                    onTextChanged: {
                                        if (text !== win.query) win.query = text;
                                        searchTimer.restart();
                                    }
                                    Txt {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: !searchInput.text
                                        text: "Buscar aplicaciones… (Ctrl+F)"
                                        color: Theme.fgMuted
                                    }
                                }
                                IconButton {
                                    visible: win.query !== ""
                                    icon: "close"
                                    iconSize: 16
                                    implicitWidth: 28; implicitHeight: 28
                                    onClicked: { win.query = ""; win.activeQuery = ""; }
                                }
                            }
                        }

                        // Filtros: Todos / Flatpak / Repo
                        RowLayout {
                            spacing: 6
                            Repeater {
                                model: [{ id: "todos", t: "Todos" }, { id: "flatpak", t: "Flatpak" }, { id: "repo", t: "Repo" }]
                                Rectangle {
                                    id: fChip
                                    required property var modelData
                                    readonly property bool on: win.sourceFilter === modelData.id
                                    implicitWidth: fTxt.implicitWidth + 24
                                    implicitHeight: 36
                                    radius: 18
                                    color: on ? Theme.primary : fArea.containsMouse ? Theme.surfaceHigh : Theme.surfaceContainer
                                    border.width: on ? 0 : 1
                                    border.color: Theme.outlineVariant
                                    Txt {
                                        id: fTxt
                                        anchors.centerIn: parent
                                        text: fChip.modelData.t
                                        font.pixelSize: Theme.textSmall + 1
                                        font.weight: fChip.on ? Font.Bold : Font.Medium
                                        color: fChip.on ? Theme.primaryFg : Theme.fg
                                    }
                                    MouseArea {
                                        id: fArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: win.sourceFilter = fChip.modelData.id
                                    }
                                }
                            }
                        }
                    }

                    // Avisos del catálogo (p. ej. falta AppStream local)
                    Rectangle {
                        visible: win.catalogNotices.length > 0 && !win.selectedApp && win.section !== "actualizaciones"
                        Layout.fillWidth: true
                        implicitHeight: noticeRow.implicitHeight + 18
                        radius: Theme.radiusSmall
                        color: Theme.alpha(Theme.tertiary, 0.14)
                        border.width: 1
                        border.color: Theme.alpha(Theme.tertiary, 0.45)
                        RowLayout {
                            id: noticeRow
                            anchors.fill: parent; anchors.margins: 10
                            spacing: 10
                            Icon { text: "info"; size: 18; color: Theme.tertiary }
                            Txt { Layout.fillWidth: true; text: win.catalogNotices.join(" "); font.pixelSize: Theme.textSmall; wrapMode: Text.WordWrap }
                            PillButton {
                                text: "Actualizar catálogo"
                                icon: "refresh"
                                enabled_: !win.refreshBusy
                                onClicked: win.refreshAppStream()
                            }
                        }
                    }

                    // Progreso en vivo de instalar/desinstalar
                    Rectangle {
                        id: opBox
                        visible: win.opBusy || win.opStatus !== "idle"
                        Layout.fillWidth: true
                        implicitHeight: opCol.implicitHeight + 20
                        radius: Theme.radius
                        color: Theme.surfaceContainer
                        readonly property color opColr: win.opStatus === "err" ? Theme.error
                                                      : win.opStatus === "cancelled" ? Theme.tertiary
                                                      : Theme.primary
                        border.width: 1
                        border.color: Theme.alpha(opColr, 0.45)

                        ColumnLayout {
                            id: opCol
                            anchors.fill: parent; anchors.margins: 12
                            spacing: 8
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                Icon {
                                    text: win.opStatus === "ok" ? "check_circle" : win.opStatus === "err" ? "error" : win.opStatus === "cancelled" ? "cancel" : "downloading"
                                    size: 18; fill: 1
                                    color: opBox.opColr
                                }
                                Txt {
                                    Layout.fillWidth: true
                                    text: win.opStatus === "ok" ? win.opAppName + " — " + (win.opAction === "desinstalar" ? "Desinstalado correctamente" : "Instalado correctamente")
                                        : (win.opAction === "desinstalar" ? "Desinstalando " : "Instalando ") + win.opAppName + " — " + (win.opFinalText || win.opStepText)
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }
                                IconButton {
                                    visible: !win.opBusy
                                    icon: "close"
                                    iconSize: 16
                                    implicitWidth: 26; implicitHeight: 26
                                    onClicked: { win.opStatus = "idle"; win.opLogs = []; win.opWarnings = []; }
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 6; radius: 3
                                color: Theme.surfaceHigh
                                clip: true
                                Rectangle {
                                    height: parent.height; radius: 3
                                    width: Math.max(win.opBusy ? 20 : 0, parent.width * win.opProgress)
                                    color: opBox.opColr
                                    Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                                }
                            }
                            Repeater {
                                model: win.opWarnings
                                Txt { required property string modelData; Layout.fillWidth: true; text: "Aviso: " + modelData; font.pixelSize: Theme.textSmall; color: Theme.tertiary; wrapMode: Text.WordWrap }
                            }
                            ColumnLayout {
                                visible: win.opLogs.length > 0
                                Layout.fillWidth: true
                                spacing: 2
                                Repeater {
                                    model: win.opLogs.slice(-5)
                                    Txt {
                                        required property string modelData
                                        Layout.fillWidth: true
                                        text: modelData
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: Theme.textSmall - 1
                                        color: modelData.startsWith("› ") ? Theme.primary : Theme.fgMuted
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }
                    }

                    // ---------------------------------------- VISTA 1: Catálogo
                    ColumnLayout {
                        visible: !win.selectedApp && win.section !== "actualizaciones"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 12

                        // Banner DESTACADOS en Inicio sin búsqueda
                        Rectangle {
                            visible: win.section === "inicio" && win.activeQuery.trim() === "" && win.featuredApps.length > 0
                            Layout.fillWidth: true
                            implicitHeight: featCol.implicitHeight + 24
                            radius: Theme.radiusLarge
                            color: Theme.surfaceContainer
                            border.width: 1
                            border.color: Theme.alpha(Theme.primary, 0.30)

                            ColumnLayout {
                                id: featCol
                                anchors.fill: parent; anchors.margins: 14
                                spacing: 10
                                RowLayout {
                                    Layout.fillWidth: true
                                    Txt { text: "DESTACADOS"; font.pixelSize: Theme.textSmall; font.weight: Font.Bold; color: Theme.primary; font.letterSpacing: 1.1 }
                                    Item { Layout.fillWidth: true }
                                    Txt { text: "Selección curada para RanitaxOS"; font.pixelSize: Theme.textSmall; color: Theme.fgMuted }
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10
                                    Repeater {
                                        model: win.featuredApps.slice(0, 3)
                                        Rectangle {
                                            id: fCard
                                            required property var modelData
                                            Layout.fillWidth: true
                                            Layout.preferredWidth: 1
                                            implicitHeight: 74
                                            radius: Theme.radius
                                            color: fCardArea.containsMouse ? Theme.surfaceHighest : Theme.surfaceHigh
                                            border.width: 1
                                            border.color: fCardArea.containsMouse ? Theme.primary : Theme.outlineVariant
                                            Behavior on color { ColorAnimation { duration: Theme.animFast } }

                                            RowLayout {
                                                anchors.fill: parent; anchors.margins: 12
                                                spacing: 10
                                                StoreAppIcon { iconSource: fCard.modelData.icono; size: 42 }
                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 2
                                                    Txt { Layout.fillWidth: true; text: fCard.modelData.nombre; font.weight: Font.Bold; elide: Text.ElideRight }
                                                    Txt { Layout.fillWidth: true; text: fCard.modelData.resumen; font.pixelSize: Theme.textSmall; color: Theme.fgMuted; elide: Text.ElideRight }
                                                }
                                            }
                                            MouseArea {
                                                id: fCardArea
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: win.openDetail(fCard.modelData)
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Colecciones curadas (Inicio, sin búsqueda): filtran la rejilla por la colección elegida
                        Flow {
                            Layout.fillWidth: true
                            visible: win.section === "inicio" && win.activeQuery.trim() === "" && win.collections.length > 0
                            spacing: 8
                            Repeater {
                                model: [{ clave: "", titulo: "Todo" }].concat(win.collections)
                                Rectangle {
                                    id: colChip
                                    required property var modelData
                                    readonly property bool on: win.collection === modelData.clave
                                    implicitWidth: colChipTxt.implicitWidth + 28; implicitHeight: 34; radius: 17
                                    color: on ? Theme.primaryContainer : colChipArea.containsMouse ? Theme.surfaceHighest : Theme.surfaceHigh
                                    border.width: on ? 0 : 1; border.color: Theme.alpha(Theme.fg, 0.1)
                                    Behavior on color { ColorAnimation { duration: Theme.animFast } }
                                    Txt { id: colChipTxt; anchors.centerIn: parent; text: colChip.modelData.titulo; font.pixelSize: Theme.textSmall + 1; font.weight: Font.DemiBold; color: colChip.on ? Theme.primaryContainerFg : Theme.fg }
                                    MouseArea { id: colChipArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.collection = colChip.modelData.clave }
                                }
                            }
                        }

                        // Encabezado del listado
                        RowLayout {
                            Layout.fillWidth: true
                            Icon {
                                visible: !win.online
                                text: "wifi_off"
                                size: 16
                                color: Theme.error
                            }
                            Txt {
                                Layout.fillWidth: true
                                text: win.catalogBusy ? "Cargando catálogo…"
                                    : !win.online ? win.offlineText
                                    : win.catalogErr ? win.catalogErr
                                    : win.filteredApps.length + (win.filteredApps.length === 1 ? " aplicación" : " aplicaciones")
                                font.pixelSize: Theme.textSmall
                                font.weight: Font.DemiBold
                                color: (win.catalogErr || !win.online) ? Theme.error : Theme.fgMuted
                                elide: Text.ElideRight
                                verticalAlignment: Text.AlignVCenter
                            }
                        }

                        // Grilla virtualizada de 3 columnas (3 400+ apps sin costo de RAM)
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            GridView {
                                id: appGrid
                                anchors.fill: parent
                                clip: true
                                model: win.filteredApps
                                readonly property int cols: Math.max(1, Math.min(3, Math.floor(width / 250)))
                                cellWidth: Math.floor(width / cols)
                                cellHeight: 112
                                cacheBuffer: 240
                                boundsBehavior: Flickable.StopAtBounds
                                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                                delegate: Item {
                                    id: cell
                                    required property var modelData
                                    width: appGrid.cellWidth
                                    height: appGrid.cellHeight

                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: 5
                                        radius: Theme.radius
                                        color: cardArea.containsMouse ? Theme.surfaceHigh : Theme.surfaceContainer
                                        border.width: 1
                                        border.color: cardArea.containsMouse ? Theme.primary : Theme.outlineVariant
                                        Behavior on color { ColorAnimation { duration: Theme.animFast } }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.margins: 12
                                            spacing: 12

                                            StoreAppIcon { iconSource: cell.modelData.icono; size: 46 }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                Layout.fillHeight: true
                                                spacing: 3

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 6
                                                    Txt {
                                                        Layout.fillWidth: true
                                                        text: cell.modelData.nombre
                                                        font.weight: Font.Bold
                                                        elide: Text.ElideRight
                                                    }
                                                    Rectangle {
                                                        implicitWidth: srcTxt.implicitWidth + 10
                                                        implicitHeight: 18
                                                        radius: 9
                                                        color: cell.modelData.instalada ? Theme.alpha(Theme.primary, 0.20) : Theme.surfaceHigh
                                                        Txt {
                                                            id: srcTxt
                                                            anchors.centerIn: parent
                                                            text: cell.modelData.instalada ? "Instalada" : win.originLabel(cell.modelData.origen)
                                                            font.pixelSize: Theme.textSmall - 2
                                                            font.weight: Font.Bold
                                                            color: cell.modelData.instalada ? Theme.primary : Theme.fgMuted
                                                        }
                                                    }
                                                }

                                                Txt {
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true
                                                    text: cell.modelData.resumen || cell.modelData.id
                                                    font.pixelSize: Theme.textSmall
                                                    color: Theme.fgMuted
                                                    wrapMode: Text.WordWrap
                                                    maximumLineCount: 2
                                                    elide: Text.ElideRight
                                                }
                                            }
                                        }

                                        MouseArea {
                                            id: cardArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: win.openDetail(cell.modelData)
                                        }
                                    }
                                }
                            }

                            Txt {
                                anchors.centerIn: parent
                                visible: !win.catalogBusy && win.filteredApps.length === 0
                                width: Math.min(parent.width - 48, 520)
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.WordWrap
                                maximumLineCount: 3
                                elide: Text.ElideRight
                                text: !win.online ? win.offlineText
                                    : win.activeQuery !== "" ? "No hay coincidencias para «" + win.activeQuery + "»." : "Sin aplicaciones en esta sección."
                                color: win.online ? Theme.fgMuted : Theme.error
                            }
                        }
                    }

                    // ---------------------------------------- VISTA 2: Ficha de detalle
                    Flickable {
                        visible: win.selectedApp !== null
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentWidth: width
                        contentHeight: detCol.implicitHeight + 40
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        ColumnLayout {
                            id: detCol
                            width: parent.width - 10
                            spacing: 16

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10
                                PillButton {
                                    icon: "arrow_back"
                                    text: "Volver"
                                    onClicked: win.selectedApp = null
                                }
                                Item { Layout.fillWidth: true }
                            }

                            // Encabezado de la app
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: detHead.implicitHeight + 32
                                radius: Theme.radiusLarge
                                color: Theme.surfaceContainer
                                border.width: 1
                                border.color: Theme.outlineVariant

                                RowLayout {
                                    id: detHead
                                    anchors.fill: parent; anchors.margins: 16
                                    spacing: 18

                                    StoreAppIcon { iconSource: win.selectedApp?.icono ?? ""; size: 72 }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 4
                                        Txt {
                                            Layout.fillWidth: true
                                            text: win.detailFields.nombre || (win.selectedApp?.nombre ?? "")
                                            font.pixelSize: Theme.textTitle
                                            font.weight: Font.Bold
                                            wrapMode: Text.WordWrap
                                        }
                                        Txt {
                                            Layout.fillWidth: true
                                            text: win.detailFields.resumen || (win.selectedApp?.resumen ?? "")
                                            color: Theme.fgMuted
                                            wrapMode: Text.WordWrap
                                        }
                                        RowLayout {
                                            spacing: 8
                                            Layout.topMargin: 4
                                            Rectangle {
                                                implicitWidth: origTag.implicitWidth + 14; implicitHeight: 22; radius: 11
                                                color: Theme.surfaceHigh
                                                Txt { id: origTag; anchors.centerIn: parent; text: win.originLabel(win.selectedApp?.origen ?? ""); font.pixelSize: Theme.textSmall; font.weight: Font.DemiBold }
                                            }
                                            Txt {
                                                visible: !!win.detailFields.desarrollador
                                                text: win.detailFields.desarrollador ?? ""
                                                font.pixelSize: Theme.textSmall
                                                color: Theme.fgMuted
                                            }
                                        }
                                    }

                                    PillButton {
                                        visible: !(win.selectedApp?.instalada ?? false)
                                        icon: "download"
                                        text: "Instalar"
                                        primary: true
                                        enabled_: !win.opBusy
                                        onClicked: win.runAppAction(win.selectedApp, "instalar")
                                    }
                                    PillButton {
                                        visible: win.selectedApp?.instalada ?? false
                                        icon: "open_in_new"
                                        text: "Abrir"
                                        strong: true
                                        onClicked: win.launchApp(win.selectedApp)
                                    }
                                    PillButton {
                                        visible: win.selectedApp?.instalada ?? false
                                        icon: "delete"
                                        text: "Desinstalar"
                                        danger: true
                                        enabled_: !win.opBusy
                                        onClicked: win.confirmUninstall = true
                                    }
                                }
                            }

                            // Confirmación explícita al desinstalar
                            Rectangle {
                                visible: win.confirmUninstall
                                Layout.fillWidth: true
                                implicitHeight: unConfRow.implicitHeight + 22
                                radius: Theme.radiusSmall
                                color: Theme.alpha(Theme.tertiary, 0.14)
                                border.width: 1
                                border.color: Theme.alpha(Theme.tertiary, 0.5)
                                RowLayout {
                                    id: unConfRow
                                    anchors.fill: parent; anchors.margins: 11
                                    spacing: 10
                                    Icon { text: "warning"; size: 20; fill: 1; color: Theme.tertiary }
                                    Txt {
                                        Layout.fillWidth: true
                                        text: "¿Desinstalar " + (win.selectedApp?.nombre ?? "") + "?"
                                        wrapMode: Text.WordWrap
                                    }
                                    PillButton { text: "Cancelar"; onClicked: win.confirmUninstall = false }
                                    PillButton { text: "Confirmar"; icon: "delete"; danger: true; onClicked: win.runAppAction(win.selectedApp, "desinstalar") }
                                }
                            }

                            // Ficha de metadatos (tamaño solo si existe: repo sí, flatpak local no)
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10
                                Repeater {
                                    model: [
                                        { k: "Versión", v: win.detailFields.version || "" },
                                        { k: "Licencia", v: win.detailFields.licencia || "" },
                                        { k: "Tamaño", v: win.detailFields.tamano || "" },
                                        { k: "ID", v: win.selectedApp?.id ?? "" }
                                    ].filter(m => m.v !== "")
                                    Rectangle {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        implicitHeight: 58
                                        radius: Theme.radiusSmall
                                        color: Theme.surfaceContainer
                                        border.width: 1
                                        border.color: Theme.outlineVariant
                                        ColumnLayout {
                                            anchors.fill: parent; anchors.margins: 10
                                            spacing: 2
                                            Txt { text: modelData.k; font.pixelSize: Theme.textSmall - 1; color: Theme.fgMuted }
                                            Txt { Layout.fillWidth: true; text: modelData.v; font.weight: Font.DemiBold; font.pixelSize: Theme.textSmall; elide: Text.ElideRight }
                                        }
                                    }
                                }
                            }

                            // Descripción completa (sin capturas remotas)
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: descCol.implicitHeight + 28
                                radius: Theme.radius
                                color: Theme.surfaceContainer
                                border.width: 1
                                border.color: Theme.outlineVariant
                                ColumnLayout {
                                    id: descCol
                                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                                    anchors.margins: 14
                                    spacing: 8
                                    Txt { text: "Descripción"; font.weight: Font.Bold }
                                    Txt {
                                        Layout.fillWidth: true
                                        text: win.detailBusy ? "Cargando información…"
                                            : win.detailErr ? win.detailErr
                                            : (win.detailFields.descripcion || win.detailFields.resumen || win.selectedApp?.resumen || "Sin descripción adicional.")
                                        color: win.detailErr ? Theme.error : Theme.fg
                                        wrapMode: Text.WordWrap
                                        maximumLineCount: 400
                                        elide: Text.ElideNone
                                        verticalAlignment: Text.AlignTop
                                        lineHeight: 1.3
                                    }
                                    Txt {
                                        visible: !!win.detailFields.web
                                        Layout.fillWidth: true
                                        text: "Sitio web: " + (win.detailFields.web ?? "")
                                        font.pixelSize: Theme.textSmall
                                        color: Theme.fgMuted
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }
                    }

                    // ---------------------------------------- VISTA 3: Actualizaciones unificadas
                    ColumnLayout {
                        visible: !win.selectedApp && win.section === "actualizaciones"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 12

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Txt {
                                    text: Updates.count > 0 ? Updates.count + " actualizaciones disponibles" : "Tu sistema está al día"
                                    font.pixelSize: Theme.textTitle
                                    font.weight: Font.Bold
                                }
                                Txt {
                                    text: "Reutiliza ribbit update --progreso para paquetes del sistema y Flatpak."
                                    font.pixelSize: Theme.textSmall
                                    color: Theme.fgMuted
                                }
                            }
                            PillButton {
                                icon: "refresh"
                                text: Updates.checking ? "Buscando…" : "Buscar"
                                enabled_: !Updates.checking && !Updates.updating
                                onClicked: Updates.check()
                            }
                            PillButton {
                                icon: "system_update_alt"
                                text: "Actualizar todo"
                                primary: true
                                enabled_: !Updates.updating
                                onClicked: Updates.update()
                            }
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            ListView {
                                anchors.fill: parent
                                clip: true
                                spacing: 8
                                model: Updates.list
                                boundsBehavior: Flickable.StopAtBounds
                                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                                delegate: Rectangle {
                                    required property var modelData
                                    width: ListView.view.width - 10
                                    implicitHeight: 56
                                    radius: Theme.radiusSmall
                                    color: Theme.surfaceContainer
                                    border.width: 1
                                    border.color: modelData.ranitax ? Theme.alpha(Theme.primary, 0.45) : Theme.outlineVariant

                                    RowLayout {
                                        anchors.fill: parent; anchors.margins: 12
                                        spacing: 12
                                        Icon {
                                            text: modelData.flatpak ? "widgets" : "package_2"
                                            size: 20
                                            color: modelData.ranitax ? Theme.primary : Theme.fgMuted
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Txt { text: modelData.name; font.weight: Font.DemiBold; elide: Text.ElideRight }
                                            Txt { text: modelData.from + " → " + modelData.to; font.pixelSize: Theme.textSmall; color: Theme.fgMuted }
                                        }
                                        Rectangle {
                                            visible: !!modelData.ranitax || !!modelData.flatpak
                                            implicitWidth: uTag.implicitWidth + 12; implicitHeight: 20; radius: 10
                                            color: modelData.ranitax ? Theme.alpha(Theme.primary, 0.18) : Theme.surfaceHigh
                                            Txt {
                                                id: uTag
                                                anchors.centerIn: parent
                                                text: modelData.ranitax ? "RanitaxOS" : "Flatpak"
                                                font.pixelSize: Theme.textSmall - 1
                                                font.weight: Font.Bold
                                                color: modelData.ranitax ? Theme.primary : Theme.fgMuted
                                            }
                                        }
                                    }
                                }
                            }

                            Txt {
                                anchors.centerIn: parent
                                visible: !Updates.checking && Updates.list.length === 0
                                text: "No hay actualizaciones pendientes."
                                color: Theme.fgMuted
                            }
                        }
                    }
                }
            }
        }
    }
}
