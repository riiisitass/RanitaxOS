pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Ajustes del usuario (~/.config/ranitax/settings.json), compartidos con el
// Centro Quantum, Personalizar y quantum-theme.
Singleton {
    id: root

    readonly property string path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/ranitax/settings.json"

    property alias appearance: adapter.appearance
    property alias windows: adapter.windows
    property alias keyboard: adapter.keyboard
    property alias notifications: adapter.notifications
    property alias dock: adapter.dock
    property alias layout: adapter.layout
    property alias clock: adapter.clock
    property alias ui: adapter.ui
    property alias lock: adapter.lock
    property alias ai: adapter.ai
    property alias sounds: adapter.sounds
    property alias display: adapter.display
    property alias mouse: adapter.mouse
    property alias touchpad: adapter.touchpad
    property alias controlCenter: adapter.controlCenter

    // ---------------------------------------------------- fondos animados (video o GIF)
    // Para lo que no reproduce video (bloqueo, bienvenida, vistas previas, colores del
    // fondo) se usa un cuadro fijo del video, guardado en ~/.local/state/ranitax/stills.
    readonly property string stillsDir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/ranitax/stills"
    function isAnimated(p: string): bool { return /\.(mp4|webm|mkv|mov|m4v|gif)$/i.test(p || ""); }
    function isVideo(p: string): bool { return /\.(mp4|webm|mkv|mov|m4v)$/i.test(p || ""); }
    function stillFor(p: string): string { return isAnimated(p) ? stillsDir + "/" + Qt.md5(p) + ".jpg" : p; }
    readonly property bool wallAnimated: isAnimated(appearance.wallpaper)
    property int stillRev: 0
    // ruta (o URL lista para Image) del fondo como imagen fija
    readonly property string wallStill: stillFor(appearance.wallpaper)
    function stillUrl(p: string): string {
        if (!p || p === "ranitax:live") return "";
        return "file://" + stillFor(p) + (isAnimated(p) ? "?r=" + stillRev : "");
    }
    function makeStill(p: string): void {
        if (!isAnimated(p)) return;
        stillProc.command = ["sh", "-c", "mkdir -p \"$(dirname \"$2\")\" && { [ -s \"$2\" ] || ffmpeg -v error -y -ss 0.3 -i \"$1\" -frames:v 1 -vf scale=1920:-2 \"$2\"; }",
                             "sh", p, stillFor(p)];
        stillProc.running = true;
    }
    Process { id: stillProc; onExited: root.stillRev++ }

    // Script que lista los fondos (imágenes, videos y GIF) de las carpetas dadas y, de paso,
    // prepara el cuadro fijo de cada fondo animado (para las miniaturas). Uso:
    //   ["bash", "-c", Settings.wallListScript, "bash", carpeta1, carpeta2, …]
    readonly property string wallListScript:
        "stills=\"" + stillsDir + "\"; mkdir -p \"$stills\"; " +
        "for d in \"$@\"; do if [ -d \"$d\" ]; then find \"$d\" -maxdepth 1 -type f \\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' " +
        "-o -iname '*.gif' -o -iname '*.mp4' -o -iname '*.webm' -o -iname '*.mkv' -o -iname '*.mov' -o -iname '*.m4v' \\) | sort; " +
        "elif [ -f \"$d\" ]; then printf '%s\\n' \"$d\"; fi; done | awk '!seen[$0]++' | " +
        "while IFS= read -r f; do case \"${f,,}\" in *.gif|*.mp4|*.webm|*.mkv|*.mov|*.m4v) " +
        "h=$(printf %s \"$f\" | md5sum | cut -c1-32); [ -s \"$stills/$h.jpg\" ] || ffmpeg -v error -y -ss 0.3 -i \"$f\" -frames:v 1 -vf scale=480:-2 \"$stills/$h.jpg\" </dev/null;; esac; " +
        "printf '%s\\n' \"$f\"; done"
    // miniatura: thumbs/<nombre>.jpg si la hay; si no, el cuadro fijo (animados) o la imagen
    function wallThumbFallback(p: string): string { return "file://" + stillFor(p); }
    // Fondos propios (elegidos desde cualquier carpeta): quedan en el selector hasta que los quites
    function isSystemWall(p: string): bool {
        return !p.startsWith("/") || p.startsWith("/usr/share/backgrounds/") || p.startsWith(Quickshell.env("RANITAX_WALLPAPERS") || "/usr/share/backgrounds/ranitax");
    }
    // true cuando el archivo ya se leyó entero: antes de eso NO se escribe nada (mientras carga, las demás
    // opciones aún tienen los valores de fábrica y se guardarían encima de las tuyas)
    property bool loaded: false
    function rememberWallpaper(p: string): void {
        if (!loaded || !p || isSystemWall(p)) return;
        const old = appearance.customWallpapers ?? [];
        if (old[0] === p) return;
        set("appearance", "customWallpapers", [p].concat(old.filter(x => x !== p)).slice(0, 40));
    }
    function forgetWallpaper(p: string): void {
        set("appearance", "customWallpapers", (appearance.customWallpapers ?? []).filter(x => x !== p));
    }
    function addWallpaperDir(dir: string): void {
        const clean = (dir || "").replace(/\/+$/, "");
        if (!clean) return;
        const old = appearance.wallpaperDirs ?? [];
        if (old.includes(clean)) return;
        set("appearance", "wallpaperDirs", old.concat([clean]));
    }
    function removeWallpaperDir(dir: string): void {
        set("appearance", "wallpaperDirs", (appearance.wallpaperDirs ?? []).filter(x => x !== dir));
    }
    function isGifPath(p: string): bool { return /\.gif$/i.test(p || ""); }
    function wallIndexCommand(): var {
        const cmd = ["ranitax-fondos-indice"];
        if (appearance.workshopEnabled ?? true) cmd.push("--workshop");
        const dirs = appearance.wallpaperDirs ?? [];
        for (let i = 0; i < dirs.length; i++) if (dirs[i]) cmd.push(dirs[i]);
        return cmd;
    }
    function wallPreviewUrl(item): string {
        if (!item) return "";
        if (item.preview) return "file://" + item.preview;
        const p = item.path || "";
        if (!p) return "";
        const dir = p.substring(0, p.lastIndexOf("/"));
        const name = p.substring(p.lastIndexOf("/") + 1).replace(/\.[^.]+$/, "");
        return "file://" + dir + "/thumbs/" + name + ".jpg";
    }
    function parseWallIndex(raw: string): var {
        const items = [];
        const seen = {};
        let omitted = 0;
        const custom = appearance.customWallpapers ?? [];
        for (let i = 0; i < custom.length; i++) {
            const cp = custom[i];
            if (!cp || seen[cp]) continue;
            seen[cp] = true;
            items.push({ origin: "propio", path: cp, preview: "", title: cp.substring(cp.lastIndexOf("/") + 1), kind: isAnimated(cp) ? "video" : "imagen" });
        }
        const lines = (raw || "").split(/\r?\n/);
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i].trim();
            if (!line) continue;
            if (line.startsWith("#omitidos\t")) {
                omitted = parseInt(line.split("\t")[1], 10) || 0;
                continue;
            }
            if (line.startsWith("#")) continue;
            const cols = line.split("\t");
            if (cols.length < 2 || !cols[1] || seen[cols[1]]) continue;
            seen[cols[1]] = true;
            items.push({
                origin: cols[0] || "carpeta",
                path: cols[1],
                preview: cols[2] || "",
                title: cols[3] || cols[1].substring(cols[1].lastIndexOf("/") + 1),
                kind: cols[4] || (isAnimated(cols[1]) ? "video" : "imagen")
            });
        }
        return { items: items, omitted: omitted };
    }
    Connections {
        target: root.appearance
        function onWallpaperChanged() { root.makeStill(root.appearance.wallpaper); }
    }
    Component.onCompleted: makeStill(appearance.wallpaper)

    // RanitaxOS: la rana es solo del estilo Ranitax. Fondo neutro de los demás estilos.
    readonly property string sysWalls: Quickshell.env("RANITAX_WALLPAPERS") || "/usr/share/backgrounds/ranitax"
    readonly property string neutralWall: sysWalls + "/animados/nebulosa.mp4"
    readonly property string frogWall: sysWalls + "/charca.png"
    // Fondo que va con cada estilo (el mismo de su vista previa en la bienvenida); los demás, la nebulosa.
    readonly property var styleWalls: ({
        minimal: sysWalls + "/minimal.png",
        muelle: sysWalls + "/animados/aurora.mp4",
        clasico: sysWalls + "/glass.png"
    })

    // Valores de fábrica de todo lo visual (= estilo «Órbita», el original de Quantum). Los estilos se
    // aplican encima de esto, así un estilo siempre se ve igual.
    // Estilo de fábrica de RanitaxOS (igual a styles/0-ranitax.json).
    readonly property var ranitaxStyle: ({
        appearance: { mode: "dark", dynamicColors: false, accent: "#84B98E", panelOpacity: 0.88, wallpaper: frogWall, iconTheme: "whitesur" },
        windows: { corners: "round", animations: "smooth" }
    })

    readonly property var defaults: ({
        appearance: { mode: "dark", dynamicColors: false, accent: "#6A5CFF", panelOpacity: 0.86, blur: true, textScale: 1.0, glassTint: "",
                      glass: { bar: true, dock: true, panels: true, windows: false }, windowOpacity: 0.9, cursorTrail: false },
        layout: { style: "split", topBar: { floating: true, showApp: true, island: true } },
        dock: { floating: true, align: "center", size: "medium", autohide: false, showSearch: true, showStart: true, showTray: true, showUpdates: true, showQuarki: false,
                position: "bottom", shape: "auto", opacity: -1, showClock: true, showDesktop: false, showSysmon: false, showWeather: false,
                order: ["start", "search", "quarki", "apps", "weather", "sysmon", "tray", "clock", "desktop"] },
        clock: { format24h: true, showDate: true, showSeconds: false },
        lock: { left: ["weather", "fetch", "media"], right: ["stats", "notifs"], showNotifContent: false, city: "" },
        windows: { tiling: false, corners: "soft", animations: "normal", openAnimation: "zoom", minimizeAnimation: "squeezimize", buttonsLeft: false,
                   wobbly: false, titleHeight: 34, borderSize: 1, shadows: "soft", gaps: 10, border: "glass",
                   workspaceAnimation: "slide", dimInactive: 0,
                   titlebars: true, buttonStyle: "mac", buttonSize: "medium" }
    })
    readonly property var visualSections: ["appearance", "layout", "dock", "clock", "windows", "lock"]

    // ---------------------------------------------------- deshacer (Personalizar)
    property var _snapshot: null
    property bool changed: false

    // Guarda cómo estaba todo al abrir Personalizar.
    function snapshot(): void {
        _snapshot = visualState();
        changed = false;
    }

    function undo(): void {
        if (!_snapshot)
            return;
        setMany(_snapshot);
        changed = false;
    }

    // Copia de las secciones visuales (sin las apps fijadas).
    function visualState(): var {
        const out = {};
        for (const sec of visualSections)
            out[sec] = _read(adapter[sec], defaults[sec]);
        out.appearance.wallpaper = adapter.appearance.wallpaper;
        out.ui = { style: adapter.ui.style };
        return out;
    }

    // Lee de un JsonObject las mismas claves que tiene `template`.
    function _read(node: var, template: var): var {
        const out = {};
        for (const k of Object.keys(template))
            out[k] = Array.isArray(template[k]) ? Array.from(node[k] ?? [])
                   : template[k] !== null && typeof template[k] === "object" ? _read(node[k], template[k]) : node[k];
        return out;
    }

    // ------------------------------------------------------------- escritura
    function _merge(target: var, src: var): void {
        for (const k of Object.keys(src)) {
            const v = src[k];
            if (v !== null && typeof v === "object" && !Array.isArray(v) && target[k] !== undefined && typeof target[k] === "object")
                _merge(target[k], v);
            else if (target[k] !== undefined)
                target[k] = v;
        }
    }

    function _deepMerge(a: var, b: var): var {
        const out = JSON.parse(JSON.stringify(a));
        for (const k of Object.keys(b || {})) {
            const v = b[k];
            out[k] = v !== null && typeof v === "object" && !Array.isArray(v) && typeof out[k] === "object"
                ? _deepMerge(out[k], v) : v;
        }
        return out;
    }

    // Pide a quantum-theme que regenere colores y configuraciones.
    function applyTheme(): void {
        applyTimer.restart();
    }

    function set(section: string, key: string, value: var): void {
        if (adapter[section] === undefined)
            return;
        adapter[section][key] = value;
        if (key !== "wallpaper" && key !== "iconTheme" && key !== "customWallpapers" && key !== "desktopIcons" && !["display", "mouse", "touchpad", "sounds", "controlCenter"].includes(section))   // no son parte de los estilos
            adapter.ui.style = "custom";
        changed = true;
        file.writeAdapter();
        // la lista de fondos propios y los botones del centro de control no cambian el tema
        if (key !== "customWallpapers" && key !== "desktopIcons" && section !== "controlCenter") applyTheme();
    }

    // Cambia una clave anidada: setPath("layout.topBar.floating", false)
    function setPath(dotted: string, value: var): void {
        const parts = dotted.split(".");
        let node = adapter;
        for (let i = 0; i < parts.length - 1; i++)
            node = node[parts[i]];
        node[parts[parts.length - 1]] = value;
        adapter.ui.style = "custom";
        changed = true;
        file.writeAdapter();
        applyTheme();
    }

    // Mezcla varios ajustes de una vez (una sola escritura y un solo quantum-theme).
    function setMany(obj: var): void {
        if (!obj || typeof obj !== "object")
            return;
        for (const sec of Object.keys(obj))
            if (adapter[sec] !== undefined && typeof obj[sec] === "object")
                _merge(adapter[sec], obj[sec]);
        if (!obj.ui && Object.keys(obj).some(k => !["display", "mouse", "touchpad", "sounds"].includes(k)))
            adapter.ui.style = "custom";
        changed = true;
        file.writeAdapter();
        applyTheme();
    }

    // Aplica un estilo (valores parciales) sobre los de fábrica; el fondo se conserva
    // salvo que el estilo traiga uno.
    function applyStyle(id: string, values: var): void {
        const v = _deepMerge(defaults, values || {});
        // RanitaxOS: cada estilo trae el fondo que le va, pero solo si el actual es uno de los del
        // sistema (un fondo propio se respeta). La rana queda solo en el estilo Ranitax.
        if (id !== "ranitax" && values?.appearance?.wallpaper === undefined
                && String(adapter.appearance.wallpaper).indexOf(sysWalls + "/") === 0)
            v.appearance.wallpaper = styleWalls[id] || neutralWall;
        if (id !== "ranitax" && adapter.ui.style === "ranitax") {
            if (values?.appearance?.iconTheme === undefined && adapter.appearance.iconTheme === "whitesur")
                v.appearance.iconTheme = "papirus";
        }
        v.ui = { style: id };
        setMany(v);
    }

    // RanitaxOS: cambiar de estilo sin abrir Personalizar (terminal, scripts, pruebas):
    //   qs -c ranitax ipc call style apply quantum     (el nombre del archivo sin el número: 1-quantum.json)
    Process {
        id: styleReader
        property string wanted: ""
        command: ["sh", "-c", "for f in \"$1\"/*-\"$2\".json /usr/share/ranitax/styles/*-\"$2\".json; do [ -f \"$f\" ] && exec cat \"$f\"; done; exit 1",
                  "sh", Quickshell.shellDir + "/styles", wanted]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.applyStyle(styleReader.wanted, JSON.parse(text).settings || {});
                } catch (e) {
                    console.warn("Estilo inválido o inexistente:", styleReader.wanted);
                }
            }
        }
    }
    IpcHandler {
        target: "style"
        function apply(id: string): void {
            if (!/^[a-z0-9_-]+$/.test(id)) return;
            styleReader.wanted = id;
            styleReader.running = true;
        }
        function current(): string { return adapter.ui.style; }
    }

    // Vuelve todo lo visual a como viene RanitaxOS: el estilo Ranitax (incluido el fondo).
    function resetAll(): void {
        const v = _deepMerge(defaults, ranitaxStyle);
        v.ui = { style: "ranitax" };
        setMany(v);
    }

    // Estado de la ventana Personalizar (no cambia el aspecto del escritorio).
    function setUi(key: string, value: var): void {
        adapter.ui[key] = value;
        file.writeAdapter();
    }

    function setPinned(list: var): void {
        adapter.dock.pinned = list;
        file.writeAdapter();
    }

    Timer {
        id: applyTimer
        interval: 250
        onTriggered: themeProc.running = true
    }

    Process {
        id: themeProc
        command: ["ranitax-tema", "apply"]
    }

    // Quien prefiere editar archivos: ~/.config/ranitax/wayfire-user.ini se aplica al guardarlo
    FileView {
        path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/ranitax/wayfire-user.ini"
        watchChanges: true
        printErrors: false
        onFileChanged: root.applyTheme()
    }

    FileView {
        id: file
        path: root.path
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        // En un sistema nuevo el archivo aún no existe y no se puede vigilar: se crea
        // con los valores de fábrica para que los cambios de otros programas
        // (quantum-theme, Centro Quantum) lleguen al shell.
        onLoadFailed: error => { if (error === FileViewError.FileNotFound) writeAdapter(); root.loaded = true; }
        // Barra de tareas de fábrica de la 1.0 (con Fotón y la Store): si nadie la
        // cambió, pasa a la nueva, más limpia. Si la personalizaste, no se toca.
        onLoaded: {
            let pins = adapter.dock.pinned ?? [];
            if (pins.join(",") === "org.gnome.Nautilus,firefox,foton,quantum-store,kitty,quantum-center")
                pins = ["org.gnome.Nautilus", "firefox", "kitty", "quantum-center"];
            // Archivos (quantum-files) reemplaza a Nautilus en la barra, una sola vez
            if (!adapter.ui.filesPinned && pins.includes("org.gnome.Nautilus") && !pins.includes("quantum-files"))
                pins = pins.map(p => p === "org.gnome.Nautilus" ? "quantum-files" : p);
            if (pins.join(",") !== (adapter.dock.pinned ?? []).join(","))
                root.setPinned(pins);
            if (!adapter.ui.filesPinned) root.setUi("filesPinned", true);
            root.loaded = true;
            root.rememberWallpaper(adapter.appearance.wallpaper);
        }

        JsonAdapter {
            id: adapter

            property JsonObject appearance: JsonObject {
                property string mode: "dark"
                property bool dynamicColors: false
                property string accent: "#84B98E"   // RanitaxOS: de fábrica, el estilo Ranitax
                property string wallpaper: root.frogWall
                property var customWallpapers: []        // fondos propios guardados en el selector
                property var wallpaperDirs: []           // carpetas personalizadas de fondos
                property bool workshopEnabled: true      // autodetección de Steam Workshop (Wallpaper Engine)
                property bool desktopIcons: true         // íconos en el escritorio (carpeta Escritorio + Papelera)
                property string glassTint: ""            // color del vidrio de barras y paneles ("" = neutro, "accent" o #RRGGBB)
                property string iconTheme: "whitesur"     // papirus | tela | fluent | whitesur | colloid | candy
                property real panelOpacity: 0.88
                property bool blur: true
                property bool cursorTrail: false         // estela de luz detrás del mouse (modules/CursorTrail)
                property real textScale: 1.0
                // Efecto vidrio (Personalizar): qué partes son translúcidas con desenfoque
                property JsonObject glass: JsonObject {
                    property bool bar: true
                    property bool dock: true
                    property bool panels: true
                    property bool windows: false
                }
                property real windowOpacity: 0.9
            }
            property JsonObject windows: JsonObject {
                property bool tiling: false
                property string corners: "round"         // sharp | soft | round
                property string animations: "smooth"     // none | fast | normal | smooth
                property string openAnimation: "zoom"    // zoom | fade | fire | spin
                property string minimizeAnimation: "squeezimize" // zoom | squeezimize | none
                property bool buttonsLeft: false
                property bool wobbly: false
                property int titleHeight: 34
                property int borderSize: 1
                // decoración (las aplica ranitax-tema en Hyprland)
                property string shadows: "soft"          // none | soft | strong
                property int gaps: 10                    // separación entre ventanas y con el borde (px)
                property string border: "glass"          // glass (brillo casi invisible) | accent | animated
                property string workspaceAnimation: "slide" // slide | slidevert | fade
                property real dimInactive: 0             // 0 = no; hasta 0.5 = oscurece las ventanas de fondo
                // barras de título de todas las ventanas (plugin hyprbars)
                property bool titlebars: true
                property string buttonStyle: "mac"       // mac (círculos de color) | modern | minimal
                property string buttonSize: "medium"     // small | medium | large
            }
            property JsonObject keyboard: JsonObject {
                property string layout: ""
                property string variant: ""
                property string options: "grp:alt_shift_toggle"
            }
            // Pantalla: monitores, luz nocturna y ajustes de imagen
            property JsonObject display: JsonObject {
                property string primary: ""              // nombre de pantalla principal ("" = primera detectada)
                property bool primaryOnly: false         // barra, dock e isla solo en el monitor principal
                property bool nightLight: false
                property string nightMode: "manual"      // manual | sunset | schedule
                property string nightFrom: "21:00"
                property string nightTo: "07:00"
                property int temperature: 4000           // kelvin (6500 = neutro)
                property real brightness: 1.0            // brillo por software (0.3..1)
                property real contrast: 1.0              // 0.5..1.5
                property real gamma: 1.0                 // 0.5..2
                property real saturation: 1.0            // 0..2 (filtro de Wayfire si no es 1)
            }
            // Mouse y touchpad (van a la sección [input] de wayfire.ini)
            property JsonObject mouse: JsonObject {
                property real speed: 0                   // -1..1
                property bool accel: true                // false = perfil plano (sin aceleración)
                property bool natural: false
                property real scrollSpeed: 1.0
                property bool leftHanded: false
                property int cursorSize: 24
            }
            property JsonObject touchpad: JsonObject {
                property real speed: 0
                property bool tapToClick: true
                property bool natural: true
                property bool disableWhileTyping: true
                property real scrollSpeed: 1.0
                property string clickMethod: "clickfinger"   // clickfinger (dos dedos) | button-areas (esquina)
            }
            property JsonObject notifications: JsonObject {
                property bool dnd: false
            }
            // Centro de control: botones rápidos de la cuadrícula, en orden (se quitan y añaden con «Editar»).
            // dark · dnd · night · game · tiling · dynamic · screenshot · clipboard · wallpapers
            property JsonObject controlCenter: JsonObject {
                property var tiles: ["dark", "dnd", "night", "game", "tiling", "dynamic"]
            }
            property JsonObject dock: JsonObject {
                // apps fijadas en la barra de tareas (ids de .desktop)
                property var pinned: ["thunar", "librewolf", "kitty", "steam", "org.gnome.Software"]
                property bool floating: true
                property string align: "center"          // center | left
                property string size: "medium"           // small | medium | large
                property bool autohide: false
                property bool showSearch: true
                property bool showStart: true
                property bool showTray: true
                property bool showUpdates: true
                property bool showQuarki: false          // Quarki (el asistente) en la barra de tareas (se activa en Personalizar)
                property string position: "bottom"       // bottom | top (arriba: siempre en modo «una sola barra»)
                property string shape: "auto"            // auto (según el estilo) | floating | attached | dock
                property real opacity: -1                // fondo de la barra 0..1 (0 = totalmente transparente); -1 = según «vidrio»
                property bool showClock: true            // reloj en la barra (modo «una sola barra»)
                property bool showDesktop: false         // botón «Mostrar escritorio»
                property bool showSysmon: false          // uso del procesador y la memoria
                property bool showWeather: false         // clima
                // orden de los elementos; los que van después de «apps» se alinean a la derecha
                property var order: ["start", "search", "quarki", "apps", "weather", "sysmon", "tray", "clock", "desktop"]
            }
            property JsonObject layout: JsonObject {
                property string style: "split"           // split (barra arriba + dock) | single (una barra abajo)
                property JsonObject topBar: JsonObject {
                    property bool floating: true
                    property bool showApp: true
                    property bool island: true             // isla dinámica arriba al centro (modules/island)
                }
            }
            property JsonObject clock: JsonObject {
                property bool format24h: true
                property bool showDate: true
                property bool showSeconds: false
            }
            // Pantalla de bloqueo: tarjetas de cada lado (en orden) y privacidad
            property JsonObject lock: JsonObject {
                property var left: ["weather", "fetch", "media"]
                property var right: ["stats", "notifs"]
                property bool showNotifContent: false
                property string city: ""
            }
            // Asistente con IA local (Ollama): modelo elegido ("" = el primero instalado)
            property JsonObject ai: JsonObject {
                property string model: ""
            }
            // Sonidos del sistema
            property JsonObject sounds: JsonObject {
                property string pack: "quantum"          // quantum | cristal | zen | espacial | minimo | burbujas | piano | synthwave
                property bool enabled: true
                property bool startup: true
                property real volume: 0.6
            }
            property JsonObject ui: JsonObject {
                property bool welcomed: false            // ya pasó por la bienvenida del primer inicio
                property string shell: "caelestial"      // caelestial | atomic (de cristal) | serpantium
                property bool filesPinned: false         // ya se cambió Nautilus por Archivos en la barra
                property string serpApps: "bar"          // Serpantium: apps en la barra de arriba (bar) o en un dock abajo (dock)
                property var before: ({})                // fondo y colores de antes de Serpantium (para volver)
                property bool advanced: false
                property string style: "ranitax"
                property string page: "styles"
            }
        }
    }
}
