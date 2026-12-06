import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.components

// Pasar desde Windows: busca la partición de Windows (arranque dual), elige la cuenta y qué traer, y copia con
// ranitax-migrar. Nunca borra ni pisa nada: todo va a «De Windows» dentro de tus carpetas.
ColumnLayout {
    id: page
    spacing: 24

    property string state_: "idle"          // idle | searching | found | copying | done
    property var accounts: []               // [{path, name, part, folders: [{path, key, bytes}], favs: [{browser, n}]}]
    property var errors: []
    property int current: 0
    property var picked: ({})               // clave → true
    property real done_: 0
    property real total: 1
    property string fileNow: ""
    property string result: ""
    property bool resultOk: true

    readonly property var account: accounts[current] ?? null
    readonly property var labels: ({ documentos: ["Documentos", "description"], imagenes: ["Imágenes", "image"],
                                     musica: ["Música", "music_note"], videos: ["Videos", "movie"],
                                     escritorio: ["Escritorio", "desktop_windows"], descargas: ["Descargas", "download"] })

    function human(b: real): string {
        if (b >= 1e9) return (b / 1e9).toFixed(1).replace(".", ",") + " GB";
        if (b >= 1e6) return Math.round(b / 1e6) + " MB";
        if (b >= 1e3) return Math.round(b / 1e3) + " KB";
        return b + " B";
    }
    function search(): void {
        accounts = []; errors = []; current = 0; state_ = "searching";
        finder.buf = [];
        finder.running = true;
    }
    function selectAccount(i: int): void {
        current = i;
        const p = {};
        // por defecto todo menos Descargas (suele ser lo más pesado y lo que menos se extraña)
        for (const f of (accounts[i]?.folders ?? [])) if (f.key !== "descargas") p[f.key] = true;
        if ((accounts[i]?.favs ?? []).length) p.favoritos = true;
        picked = p;
    }
    function toggle(k: string): void {
        const p = Object.assign({}, picked);
        if (p[k]) delete p[k]; else p[k] = true;
        picked = p;
    }
    readonly property var pickedKeys: Object.keys(picked).filter(k => picked[k])
    readonly property real pickedBytes: (account?.folders ?? []).filter(f => picked[f.key]).reduce((a, f) => a + f.bytes, 0)
    function start(): void {
        if (!account || !pickedKeys.length) return;
        done_ = 0; total = 1; fileNow = ""; result = "";
        copier.command = ["ranitax-migrar", "copiar", account.path].concat(pickedKeys);
        state_ = "copying";
        copier.running = true;
    }

    Process {
        id: finder
        property var buf: []
        command: ["ranitax-migrar", "buscar"]
        stdout: SplitParser {
            onRead: line => {
                const f = line.split("\t");
                const b = finder.buf;
                if (f[0] === "cuenta") b.push({ path: f[1], name: f[2], part: f[3] ?? "", folders: [], favs: [] });
                else if (f[0] === "carpeta" && b.length) b[b.length - 1].folders.push({ path: f[1], key: f[2], bytes: Number(f[3]) || 0 });
                else if (f[0] === "favoritos" && b.length) b[b.length - 1].favs.push({ browser: f[2], n: Number(f[3]) || 0 });
                else if (f[0] === "error") page.errors = page.errors.concat([f[2] ?? ""]);
            }
        }
        onExited: {
            page.accounts = finder.buf;
            page.state_ = page.accounts.length ? "found" : "idle";
            if (page.accounts.length) page.selectAccount(0);
            else if (!page.errors.length) page.errors = ["No se encontró ninguna partición de Windows con cuentas de usuario."];
        }
    }
    Process {
        id: copier
        stdout: SplitParser {
            onRead: line => {
                const f = line.split("\t");
                if (f[0] === "progreso") { page.done_ = Number(f[1]) || 0; page.total = Math.max(1, Number(f[2]) || 1); page.fileNow = f[3] ?? ""; }
                else if (f[0] === "fin") { page.resultOk = f[1] === "ok"; page.result = f[2] ?? ""; }
            }
        }
        onExited: {
            page.state_ = "done";
            if (!page.result) { page.resultOk = false; page.result = "La copia se detuvo antes de terminar."; }
            Quickshell.execDetached(["notify-send", "-a", "RanitaxOS", "-h", "string:x-ranitax-icon:move_to_inbox",
                                     page.resultOk ? "Tus cosas de Windows ya están aquí" : "Pasar desde Windows", page.result]);
        }
    }

    // ------------------------------------------------------------ inicio
    Group {
        title: "Trae tus cosas de Windows"
        help: "Si tienes Windows en este PC, RanitaxOS abre su partición sin modificarla y copia tus documentos, fotos, música, videos y favoritos del navegador. Nada se borra ni se pisa: todo queda en «De Windows» dentro de tus carpetas."
        icon: "move_to_inbox"
        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            PillButton {
                strong: true
                enabled_: page.state_ !== "searching" && page.state_ !== "copying"
                icon: page.state_ === "searching" ? "hourglass_top" : "search"
                text: page.state_ === "searching" ? "Buscando…" : page.accounts.length ? "Buscar de nuevo" : "Buscar Windows"
                onClicked: page.search()
            }
            Txt {
                Layout.fillWidth: true
                text: "Puede pedirte la contraseña para abrir la partición."
                color: Theme.fgMuted; font.pixelSize: Theme.textSmall
                elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
            }
        }
        Repeater {
            model: page.errors
            RowLayout {
                required property string modelData
                Layout.fillWidth: true
                spacing: 8
                Icon { text: "error"; size: 18; color: Theme.error }
                Txt { Layout.fillWidth: true; text: modelData; color: Theme.error; wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight }
            }
        }
    }

    // ------------------------------------------------------------ qué traer
    Group {
        visible: page.state_ === "found" || page.state_ === "copying" || page.state_ === "done"
        title: "Qué traer"
        icon: "checklist"
        OptionRow {
            visible: page.accounts.length > 1
            title: "Cuenta de Windows"
            icon: "person"
            Segmented {
                enabled: page.state_ !== "copying"
                options: page.accounts.map((a, i) => ({ v: i, t: a.name }))
                value: page.current
                onPicked: v => page.selectAccount(v)
            }
        }
        Repeater {
            model: page.account ? page.account.folders : []
            OptionRow {
                id: fr
                required property var modelData
                title: (page.labels[modelData.key] ?? [modelData.key])[0]
                icon: (page.labels[modelData.key] ?? ["", "folder"])[1]
                help: page.human(modelData.bytes)
                Toggle { enabled: page.state_ !== "copying"; checked: !!page.picked[fr.modelData.key]; onToggled: page.toggle(fr.modelData.key) }
            }
        }
        OptionRow {
            visible: !!page.account && page.account.favs.length > 0
            title: "Favoritos del navegador"
            icon: "bookmarks"
            help: page.account ? page.account.favs.map(f => ({ chrome: "Chrome", edge: "Edge", brave: "Brave" })[f.browser] + " (" + f.n + ")").join(" · ")
                                 + ". Quedan como archivo para importar en LibreWolf." : ""
            Toggle { enabled: page.state_ !== "copying"; checked: !!page.picked.favoritos; onToggled: page.toggle("favoritos") }
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 4
            spacing: 12
            Txt {
                Layout.fillWidth: true
                text: page.pickedKeys.length ? "Se copiarán " + page.human(page.pickedBytes) + " a tus carpetas." : "Elige al menos una cosa."
                color: Theme.fgMuted
                elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
            }
            PillButton {
                visible: page.state_ === "copying"
                icon: "close"; text: "Cancelar"
                onClicked: {
                    copier.signal(15);
                    copier.running = false;
                    page.state_ = "found";
                    page.fileNow = "";
                }
            }
            PillButton {
                strong: true
                enabled_: (page.state_ === "found" || page.state_ === "done") && page.pickedKeys.length > 0
                icon: "content_copy"; text: "Copiar"
                onClicked: page.start()
            }
        }
    }

    // ------------------------------------------------------------ avance y resultado
    Group {
        visible: page.state_ === "copying" || page.state_ === "done"
        title: page.state_ === "copying" ? "Copiando…" : "Listo"
        icon: page.state_ === "copying" ? "sync" : page.resultOk ? "check_circle" : "error"
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 8; radius: 4
            color: Theme.alpha(Theme.fg, 0.1)
            Rectangle {
                width: parent.width * Math.min(1, page.state_ === "done" ? 1 : page.done_ / page.total)
                height: parent.height; radius: 4
                color: page.state_ === "done" && !page.resultOk ? Theme.error : Theme.primary
                Behavior on width { NumberAnimation { duration: 200 } }
            }
        }
        Txt {
            Layout.fillWidth: true
            text: page.state_ === "copying" ? Math.round(100 * page.done_ / page.total) + " % · " + page.fileNow : page.result
            color: Theme.fgMuted
            wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
        }
        PillButton {
            visible: page.state_ === "done" && page.resultOk
            icon: "folder_open"; text: "Abrir Documentos"
            onClicked: Quickshell.execDetached(["sh", "-c", "xdg-open \"$(xdg-user-dir DOCUMENTS)/De Windows\" || xdg-open \"$HOME\""])
        }
    }
}
