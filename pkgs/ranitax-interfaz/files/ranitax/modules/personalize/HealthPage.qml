import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.components

// Salud del sistema: diagnóstico bajo demanda con ribbit doctor --tsv e instantáneas
// de recuperación (ribbit snapshots --tsv + pkexec ribbit rollback <id>). Sin demonios.
ColumnLayout {
    id: page

    spacing: 16

    property var checks: []
    property bool doctorBusy: false
    property bool doctorFull: false
    property string doctorErr: ""

    property var snaps: []
    property bool snapsBusy: false
    property string snapsErr: ""

    property string confirmSnapId: ""
    property bool rollbackBusy: false
    property string rollbackMsg: ""
    property bool rollbackError: false

    // ---- Steam con gráfica dedicada (ribbit steam dgpu)
    property bool steamConfirm: false
    property bool steamBusy: false
    property string steamMsg: ""
    property bool steamErr: false

    function runSteamDgpu(): void {
        if (steamBusy) return;
        steamConfirm = false;
        steamBusy = true;
        steamMsg = "";
        steamErr = false;
        steamProc._out = "";
        steamProc.running = true;
    }

    // ---- Secure Boot (sbctl): ribbit secureboot --tsv y activar --progreso
    property bool sbBusy: false
    property string sbKey: ""           // sin-uefi | desactivado | modo-setup | activo-propio | activo-ajeno
    property string sbText: ""
    property string sbErr: ""
    property var sbFiles: []            // [{ path, signed }]
    property bool sbConfirm: false
    property bool sbActBusy: false
    property string sbActStatus: "idle" // idle | running | ok | err | cancelled
    property string sbStepKey: ""       // llaves | enrolar | firmar | verificar | fin
    property string sbStepText: ""
    property string sbFinalText: ""
    property var sbWarnings: []
    property var sbLogs: []

    readonly property real sbProgress: {
        if (sbActStatus === "ok" || sbStepKey === "fin") return 1.0;
        const map = { llaves: 0.25, enrolar: 0.55, firmar: 0.80, verificar: 0.95 };
        return map[sbStepKey] ?? (sbActBusy ? 0.10 : 0.0);
    }

    readonly property int okCount: checks.filter(c => c.state === "ok").length
    readonly property int warnCount: checks.filter(c => c.state === "warn").length
    readonly property int errCount: checks.filter(c => c.state === "err").length

    function runDoctor(full: bool): void {
        if (doctorBusy) return;
        doctorBusy = true;
        doctorFull = full;
        doctorErr = "";
        doctorProc.command = full ? ["ribbit", "doctor", "--tsv", "--completo"] : ["ribbit", "doctor", "--tsv"];
        doctorProc.running = true;
    }

    function loadSnapshots(): void {
        if (snapsBusy) return;
        snapsBusy = true;
        snapsErr = "";
        snapProc.running = true;
    }

    function runRollback(id: string): void {
        if (rollbackBusy || !id) return;
        confirmSnapId = "";
        rollbackBusy = true;
        rollbackMsg = "";
        rollbackError = false;
        rollbackProc.command = ["pkexec", "ribbit", "rollback", id];
        rollbackProc.running = true;
    }

    function loadSecureBoot(): void {
        if (sbBusy) return;
        sbBusy = true;
        sbErr = "";
        sbProc.running = true;
    }

    function appendSbLog(line: string): void {
        const next = sbLogs.concat([line]);
        sbLogs = next.length > 120 ? next.slice(next.length - 120) : next;
    }

    function handleSbLine(raw: string): void {
        const line = (raw || "").replace(/\r$/, "");
        if (!line) return;
        const p = line.split("\t");
        if (p[0] === "paso") {
            sbStepKey = p[1] ?? "";
            sbStepText = p.slice(2).join("\t") || sbStepKey;
            appendSbLog("› " + sbStepText);
        } else if (p[0] === "log") {
            const msg = p.slice(1).join("\t");
            if (msg) appendSbLog(msg);
        } else if (p[0] === "aviso") {
            const msg = p.slice(1).join("\t");
            if (msg) {
                sbWarnings = sbWarnings.concat([msg]);
                appendSbLog("Aviso: " + msg);
            }
        } else if (p[0] === "fin") {
            sbActStatus = p[1] === "ok" ? "ok" : "err";
            sbStepKey = "fin";
            const msg = p.slice(2).join("\t");
            if (msg) {
                sbStepText = msg;
                sbFinalText = msg;
                appendSbLog(msg);
            }
        } else {
            appendSbLog(line);
        }
    }

    function runSecureBootActivate(): void {
        if (sbActBusy) return;
        sbConfirm = false;
        sbWarnings = [];
        sbLogs = [];
        sbStepKey = "llaves";
        sbStepText = "Solicitando autorización…";
        sbFinalText = "";
        sbActStatus = "running";
        sbActBusy = true;
        sbActProc.running = true;
    }

    function sbColor(key: string): color {
        if (key === "activo-propio" || key === "modo-setup") return Theme.primary;
        if (key === "activo-ajeno") return Theme.error;
        if (key === "desactivado") return Theme.tertiary;
        return Theme.fgMuted;
    }

    function sbIcon(key: string): string {
        if (key === "activo-propio") return "verified_user";
        if (key === "modo-setup") return "key";
        if (key === "activo-ajeno") return "gpp_bad";
        if (key === "desactivado") return "gpp_maybe";
        return "info";
    }

    function sbTitle(key: string): string {
        if (key === "activo-propio") return "Activo con llaves propias";
        if (key === "modo-setup") return "Listo para enrolar (Setup Mode)";
        if (key === "activo-ajeno") return "Activo con llaves ajenas";
        if (key === "desactivado") return "Desactivado";
        if (key === "sin-uefi") return "Equipo sin UEFI";
        return "Comprobando…";
    }

    function sbGuide(key: string): string {
        if (key === "desactivado") {
            if (page.sbText.toLowerCase().includes("ya están enroladas"))
                return "Las llaves de RanitaxOS y Microsoft ya están enroladas. Solo falta reiniciar, entrar a la BIOS/UEFI y activar Secure Boot.";
            return "Para mantener Secure Boot encendido en dual boot con Windows: entra a la BIOS/UEFI, borra las llaves de fábrica para activar el Modo de configuración (Setup Mode) y vuelve aquí para enrolar las llaves de RanitaxOS conservando las de Microsoft.";
        }
        if (key === "modo-setup")
            return "El firmware está en Setup Mode. Al activar se enrolan las llaves de RanitaxOS junto con las de Microsoft (sbctl enroll-keys -m) para que Windows y el firmware del equipo sigan arrancando.";
        if (key === "activo-propio")
            return "GRUB y los kernels de RanitaxOS están firmados y se vuelven a firmar automáticamente en cada actualización.";
        if (key === "activo-ajeno")
            return "Secure Boot está encendido con otras llaves. Para usar las de RanitaxOS entra a la BIOS/UEFI, borra las llaves para pasar a Setup Mode y vuelve aquí.";
        if (key === "sin-uefi")
            return "Este equipo arrancó en modo BIOS legado; Secure Boot solo está disponible en sistemas UEFI.";
        return "";
    }

    function parseTsv(raw: string): var {
        return raw.split(/\r?\n/).map(l => l.trim()).filter(l => l.length > 0 && !l.startsWith("#")).map(l => l.split("\t"));
    }

    function stateColor(st: string): color {
        if (st === "err") return Theme.error;
        if (st === "warn") return Theme.tertiary;
        return Theme.primary;
    }

    function stateIcon(st: string): string {
        if (st === "err") return "error";
        if (st === "warn") return "warning";
        return "check_circle";
    }

    function stateLabel(st: string): string {
        if (st === "err") return "Error";
        if (st === "warn") return "Aviso";
        return "Correcto";
    }

    Component.onCompleted: {
        runDoctor(false);
        loadSecureBoot();
        loadSnapshots();
    }

    Process {
        id: doctorProc
        stdout: StdioCollector {
            onStreamFinished: {
                const rows = page.parseTsv(text).filter(r => r.length >= 2);
                page.checks = rows.map(r => ({
                    state: r[0] || "ok",
                    name: r[1] || "",
                    detail: r.slice(2).join(" ")
                }));
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                const e = text.trim();
                if (e && page.checks.length === 0) page.doctorErr = e;
            }
        }
        onExited: (code) => {
            page.doctorBusy = false;
            if (code !== 0 && page.checks.length === 0 && !page.doctorErr)
                page.doctorErr = "No se pudo ejecutar ribbit doctor --tsv.";
        }
    }

    Process {
        id: snapProc
        command: ["ribbit", "snapshots", "--tsv"]
        stdout: StdioCollector {
            onStreamFinished: {
                const rows = page.parseTsv(text).filter(r => r.length >= 2);
                page.snaps = rows.map(r => ({
                    id: r[0] || "",
                    date: r[1] || "",
                    kind: r[2] || "single",
                    desc: r.slice(3).join(" ")
                }));
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                const e = text.trim();
                if (e && page.snaps.length === 0) page.snapsErr = e;
            }
        }
        onExited: (code) => {
            page.snapsBusy = false;
            if (code !== 0 && page.snaps.length === 0 && !page.snapsErr)
                page.snapsErr = "No se pudieron listar las instantáneas.";
        }
    }

    Process {
        id: rollbackProc
        stdout: StdioCollector {
            onStreamFinished: {
                const out = text.trim();
                if (out) page.rollbackMsg = out.split(/\r?\n/).pop();
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                const err = text.trim();
                if (err) page.rollbackMsg = err.split(/\r?\n/).pop();
            }
        }
        onExited: (code) => {
            page.rollbackBusy = false;
            page.rollbackError = code !== 0;
            if (!page.rollbackMsg) {
                page.rollbackMsg = code === 0
                    ? "Instantánea preparada. Reinicia para arrancar en ese estado."
                    : "Restauración cancelada o con error.";
            }
            if (code === 0) page.loadSnapshots();
        }
    }

    Process {
        id: sbProc
        command: ["ribbit", "secureboot", "--tsv"]
        stdout: StdioCollector {
            onStreamFinished: {
                const rows = page.parseTsv(text);
                const files = [];
                let key = "";
                let txt = "";
                for (const r of rows) {
                    if (r[0] === "estado" && r.length >= 2) {
                        key = r[1] || "";
                        txt = r.slice(2).join(" ");
                    } else if (r[0] === "archivo" && r.length >= 3) {
                        files.push({ path: r[1] || "", signed: r[2] === "firmado" });
                    }
                }
                if (key) {
                    page.sbKey = key;
                    page.sbText = txt;
                }
                page.sbFiles = files;
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                const e = text.trim();
                if (e && !page.sbKey) page.sbErr = e;
            }
        }
        onExited: (code) => {
            page.sbBusy = false;
            if (code !== 0 && !page.sbKey && !page.sbErr)
                page.sbErr = "No se pudo consultar ribbit secureboot --tsv.";
        }
    }

    Process {
        id: sbActProc
        command: ["pkexec", "ribbit", "secureboot", "activar", "--progreso"]
        stdout: SplitParser {
            onRead: line => page.handleSbLine(line)
        }
        stderr: SplitParser {
            onRead: line => {
                const t = (line || "").trim();
                if (t) page.appendSbLog(t);
            }
        }
        onExited: (code) => {
            page.sbActBusy = false;
            if (code === 126 || code === 127) {
                page.sbActStatus = "cancelled";
                page.sbStepText = "Autorización cancelada";
                page.sbFinalText = "Cancelado: no se modificaron llaves UEFI.";
            } else if (page.sbActStatus === "running") {
                if (code === 0) {
                    page.sbActStatus = "ok";
                    page.sbStepKey = "fin";
                    page.sbFinalText = "Reinicia y activa Secure Boot en la BIOS.";
                } else {
                    page.sbActStatus = "err";
                    page.sbFinalText = "Error al activar Secure Boot (código " + code + ").";
                }
            }
            page.loadSecureBoot();
            page.runDoctor(false);
        }
    }

    // ---------------------------------------------------------------- diagnóstico
    Group {
        title: "Diagnóstico del sistema"
        help: "Comprobaciones bajo demanda con ribbit doctor. La prueba completa despierta la GPU dedicada para verificar prime-run."
        icon: "health_and_safety"

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            // Resumen numérico sobrio
            RowLayout {
                visible: !page.doctorBusy && page.checks.length > 0
                spacing: 12
                Repeater {
                    model: [
                        { st: "ok", n: page.okCount, t: "correctas" },
                        { st: "warn", n: page.warnCount, t: "avisos" },
                        { st: "err", n: page.errCount, t: "errores" }
                    ]
                    Rectangle {
                        required property var modelData
                        implicitWidth: badgeRow.implicitWidth + 18
                        implicitHeight: 30
                        radius: 15
                        color: Theme.alpha(page.stateColor(modelData.st), 0.14)
                        border.width: 1
                        border.color: Theme.alpha(page.stateColor(modelData.st), 0.35)
                        RowLayout {
                            id: badgeRow
                            anchors.centerIn: parent
                            spacing: 6
                            Icon { text: page.stateIcon(modelData.st); size: 16; fill: 1; color: page.stateColor(modelData.st) }
                            Txt { text: modelData.n + " " + modelData.t; font.pixelSize: Theme.textSmall; font.weight: Font.DemiBold }
                        }
                    }
                }
            }

            Txt {
                visible: page.doctorBusy
                text: page.doctorFull ? "Ejecutando prueba completa…" : "Comprobando sistema…"
                color: Theme.fgMuted
            }

            Item { Layout.fillWidth: true }

            PillButton {
                icon: "refresh"
                text: "Actualizar"
                enabled_: !page.doctorBusy
                onClicked: page.runDoctor(false)
            }
            PillButton {
                icon: "memory"
                text: "Prueba completa (GPU)"
                primary: true
                enabled_: !page.doctorBusy
                onClicked: page.runDoctor(true)
            }
        }

        Rectangle {
            visible: page.doctorErr !== ""
            Layout.fillWidth: true
            implicitHeight: errTxt.implicitHeight + 20
            radius: Theme.radiusSmall
            color: Theme.alpha(Theme.error, 0.12)
            border.width: 1; border.color: Theme.alpha(Theme.error, 0.35)
            Txt {
                id: errTxt
                anchors.fill: parent; anchors.margins: 10
                text: page.doctorErr
                color: Theme.fg
                wrapMode: Text.WordWrap
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: page.checks
                Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: checkRow.implicitHeight + 18
                    radius: Theme.radiusSmall
                    color: Theme.surfaceHigh
                    border.width: 1
                    border.color: Theme.alpha(page.stateColor(modelData.state), modelData.state === "ok" ? 0.15 : 0.4)
                    RowLayout {
                        id: checkRow
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 12
                        Icon {
                            text: page.stateIcon(modelData.state)
                            size: 20; fill: 1
                            color: page.stateColor(modelData.state)
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Txt { Layout.fillWidth: true; text: modelData.name; font.weight: Font.DemiBold; elide: Text.ElideRight }
                            Txt {
                                Layout.fillWidth: true
                                visible: modelData.detail !== ""
                                text: modelData.detail
                                color: Theme.fgMuted
                                font.pixelSize: Theme.textSmall
                                wrapMode: Text.WordWrap
                            }
                        }
                        Txt {
                            text: page.stateLabel(modelData.state)
                            font.pixelSize: Theme.textSmall
                            font.weight: Font.DemiBold
                            color: page.stateColor(modelData.state)
                        }
                    }
                }
            }
        }
    }

    // --------------------------------------------------------------- Secure Boot
    Group {
        title: "Secure Boot para dual boot (sbctl)"
        help: "Permite mantener Secure Boot encendido junto a Windows usando llaves propias y las de Microsoft. El USB en vivo arranca con Secure Boot desactivado."
        icon: "shield"

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Rectangle {
                visible: page.sbKey !== ""
                implicitWidth: sbBadgeRow.implicitWidth + 18
                implicitHeight: 30
                radius: 15
                color: Theme.alpha(page.sbColor(page.sbKey), 0.14)
                border.width: 1
                border.color: Theme.alpha(page.sbColor(page.sbKey), 0.38)
                RowLayout {
                    id: sbBadgeRow
                    anchors.centerIn: parent
                    spacing: 6
                    Icon { text: page.sbIcon(page.sbKey); size: 16; fill: 1; color: page.sbColor(page.sbKey) }
                    Txt { text: page.sbTitle(page.sbKey); font.pixelSize: Theme.textSmall; font.weight: Font.DemiBold }
                }
            }

            Txt {
                visible: page.sbBusy && page.sbKey === ""
                text: "Consultando estado UEFI…"
                color: Theme.fgMuted
            }

            Item { Layout.fillWidth: true }

            PillButton {
                icon: "refresh"
                text: "Recargar"
                enabled_: !page.sbBusy && !page.sbActBusy
                onClicked: page.loadSecureBoot()
            }

            PillButton {
                visible: page.sbKey === "modo-setup"
                icon: "key"
                text: "Activar y firmar"
                primary: true
                enabled_: !page.sbActBusy && !page.sbBusy
                onClicked: page.sbConfirm = true
            }
        }

        Rectangle {
            visible: page.sbErr !== ""
            Layout.fillWidth: true
            implicitHeight: sbErrTxt.implicitHeight + 20
            radius: Theme.radiusSmall
            color: Theme.alpha(Theme.error, 0.12)
            border.width: 1; border.color: Theme.alpha(Theme.error, 0.35)
            Txt {
                id: sbErrTxt
                anchors.fill: parent; anchors.margins: 10
                text: page.sbErr
                wrapMode: Text.WordWrap
            }
        }

        // Estado detallado y guía corta según el firmware
        Rectangle {
            visible: page.sbKey !== ""
            Layout.fillWidth: true
            implicitHeight: sbInfoCol.implicitHeight + 20
            radius: Theme.radiusSmall
            color: Theme.surfaceHigh
            border.width: 1
            border.color: Theme.alpha(page.sbColor(page.sbKey), 0.28)
            ColumnLayout {
                id: sbInfoCol
                anchors.fill: parent; anchors.margins: 10
                spacing: 4
                Txt {
                    Layout.fillWidth: true
                    visible: page.sbText !== ""
                    text: page.sbText ? page.sbText.charAt(0).toUpperCase() + page.sbText.slice(1) : ""
                    font.weight: Font.DemiBold
                    wrapMode: Text.WordWrap
                }
                Txt {
                    Layout.fillWidth: true
                    visible: page.sbGuide(page.sbKey) !== ""
                    text: page.sbGuide(page.sbKey)
                    color: Theme.fgMuted
                    font.pixelSize: Theme.textSmall
                    wrapMode: Text.WordWrap
                }
            }
        }

        // Confirmación explícita antes de enrolar llaves UEFI
        Rectangle {
            visible: page.sbConfirm
            Layout.fillWidth: true
            implicitHeight: sbConfRow.implicitHeight + 22
            radius: Theme.radiusSmall
            color: Theme.alpha(Theme.tertiary, 0.14)
            border.width: 1; border.color: Theme.alpha(Theme.tertiary, 0.5)
            RowLayout {
                id: sbConfRow
                anchors.fill: parent; anchors.margins: 11
                spacing: 10
                Icon { text: "warning"; size: 20; fill: 1; color: Theme.tertiary }
                Txt {
                    Layout.fillWidth: true
                    text: "¿Enrolar las llaves de RanitaxOS + Microsoft (-m) y firmar GRUB y los kernels? Se solicitará tu contraseña."
                    wrapMode: Text.WordWrap
                }
                PillButton { text: "Cancelar"; onClicked: page.sbConfirm = false }
                PillButton { text: "Enrolar ahora"; icon: "key"; primary: true; onClicked: page.runSecureBootActivate() }
            }
        }

        // Progreso y registro en vivo al activar (paso / log / aviso / fin)
        Rectangle {
            visible: page.sbActBusy || page.sbActStatus !== "idle"
            Layout.fillWidth: true
            implicitHeight: sbRunCol.implicitHeight + 22
            radius: Theme.radiusSmall
            color: Theme.surface
            border.width: 1
            readonly property color runCol: page.sbActStatus === "err" ? Theme.error
                                          : page.sbActStatus === "cancelled" ? Theme.tertiary
                                          : Theme.primary
            border.color: Theme.alpha(runCol, 0.45)

            ColumnLayout {
                id: sbRunCol
                anchors.fill: parent; anchors.margins: 11
                spacing: 8

                Txt {
                    Layout.fillWidth: true
                    text: page.sbFinalText || page.sbStepText || "Procesando…"
                    font.weight: Font.DemiBold
                    color: page.sbActStatus === "err" ? Theme.error
                         : page.sbActStatus === "cancelled" ? Theme.tertiary
                         : Theme.primary
                    wrapMode: Text.WordWrap
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 6
                    radius: 3
                    color: Theme.surfaceHigh
                    clip: true
                    Rectangle {
                        height: parent.height
                        radius: 3
                        width: Math.max(page.sbActBusy ? 18 : 0, parent.width * page.sbProgress)
                        color: page.sbActStatus === "err" ? Theme.error
                             : page.sbActStatus === "cancelled" ? Theme.tertiary
                             : Theme.primary
                        Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                    }
                }

                Repeater {
                    model: page.sbWarnings
                    RowLayout {
                        required property string modelData
                        Layout.fillWidth: true
                        spacing: 6
                        Icon { text: "info"; size: 15; color: Theme.tertiary }
                        Txt { Layout.fillWidth: true; text: modelData; font.pixelSize: Theme.textSmall; color: Theme.fg; wrapMode: Text.WordWrap }
                    }
                }

                ColumnLayout {
                    visible: page.sbLogs.length > 0
                    Layout.fillWidth: true
                    spacing: 2
                    Repeater {
                        model: page.sbLogs.slice(-8)
                        Txt {
                            required property string modelData
                            Layout.fillWidth: true
                            text: modelData
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: Theme.textSmall - 1
                            color: modelData.startsWith("› ") ? Theme.primary : Theme.fgMuted
                            wrapMode: Text.WrapAnywhere
                        }
                    }
                }
            }
        }

        // Archivos de arranque registrados en sbctl
        ColumnLayout {
            visible: page.sbFiles.length > 0
            Layout.fillWidth: true
            spacing: 6
            Txt { text: "Archivos de arranque registrados"; font.pixelSize: Theme.textSmall; font.weight: Font.DemiBold; color: Theme.fgMuted }
            Repeater {
                model: page.sbFiles
                Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: fRow.implicitHeight + 14
                    radius: Theme.radiusSmall
                    color: Theme.surfaceHigh
                    border.width: 1
                    border.color: Theme.alpha(modelData.signed ? Theme.primary : Theme.tertiary, 0.24)
                    RowLayout {
                        id: fRow
                        anchors.fill: parent; anchors.margins: 8
                        spacing: 10
                        Icon {
                            text: modelData.signed ? "check_circle" : "warning"
                            size: 16; fill: 1
                            color: modelData.signed ? Theme.primary : Theme.tertiary
                        }
                        Txt {
                            Layout.fillWidth: true
                            text: modelData.path
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: Theme.textSmall
                            elide: Text.ElideMiddle
                        }
                        Txt {
                            text: modelData.signed ? "Firmado" : "Sin firmar"
                            font.pixelSize: Theme.textSmall
                            font.weight: Font.DemiBold
                            color: modelData.signed ? Theme.primary : Theme.tertiary
                        }
                    }
                }
            }
        }
    }

    // ---------------------------------------------------------------- instantáneas
    Group {
        title: "Instantáneas del sistema (Snapper)"
        help: "Puntos de recuperación para volver atrás tras una actualización. Restaurar pide autorización con pkexec."
        icon: "history"

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Txt {
                text: page.snapsBusy ? "Leyendo instantáneas…"
                    : page.snaps.length ? page.snaps.length + " instantáneas disponibles"
                    : "Sin instantáneas registradas"
                color: Theme.fgMuted
            }
            Item { Layout.fillWidth: true }
            PillButton {
                icon: "refresh"
                text: "Recargar"
                enabled_: !page.snapsBusy && !page.rollbackBusy
                onClicked: page.loadSnapshots()
            }
        }

        // Confirmación explícita antes de lanzar pkexec ribbit rollback
        Rectangle {
            visible: page.confirmSnapId !== ""
            Layout.fillWidth: true
            implicitHeight: confRow.implicitHeight + 22
            radius: Theme.radiusSmall
            color: Theme.alpha(Theme.tertiary, 0.14)
            border.width: 1; border.color: Theme.alpha(Theme.tertiary, 0.5)
            RowLayout {
                id: confRow
                anchors.fill: parent; anchors.margins: 11
                spacing: 10
                Icon { text: "warning"; size: 20; fill: 1; color: Theme.tertiary }
                Txt {
                    Layout.fillWidth: true
                    text: "¿Restaurar la instantánea #" + page.confirmSnapId + "? Se solicitará tu contraseña y habrá que reiniciar."
                    wrapMode: Text.WordWrap
                }
                PillButton { text: "Cancelar"; onClicked: page.confirmSnapId = "" }
                PillButton { text: "Restaurar #" + page.confirmSnapId; icon: "restore"; danger: true; onClicked: page.runRollback(page.confirmSnapId) }
            }
        }

        Rectangle {
            visible: page.rollbackMsg !== "" || page.snapsErr !== ""
            Layout.fillWidth: true
            implicitHeight: msgTxt.implicitHeight + 20
            radius: Theme.radiusSmall
            readonly property bool isErr: page.rollbackError || page.snapsErr !== ""
            color: Theme.alpha(isErr ? Theme.error : Theme.primary, 0.12)
            border.width: 1; border.color: Theme.alpha(isErr ? Theme.error : Theme.primary, 0.35)
            Txt {
                id: msgTxt
                anchors.fill: parent; anchors.margins: 10
                text: page.rollbackMsg || page.snapsErr
                wrapMode: Text.WordWrap
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: page.snaps
                Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: snapRow.implicitHeight + 18
                    radius: Theme.radiusSmall
                    color: Theme.surfaceHigh
                    border.width: 1; border.color: Theme.alpha(Theme.fg, 0.08)
                    RowLayout {
                        id: snapRow
                        anchors.fill: parent; anchors.margins: 10
                        spacing: 12
                        Rectangle {
                            implicitWidth: idTxt.implicitWidth + 14; implicitHeight: 26; radius: 8
                            color: Theme.surfaceHighest
                            Txt { id: idTxt; anchors.centerIn: parent; text: "#" + modelData.id; font.weight: Font.Bold; font.pixelSize: Theme.textSmall }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Txt {
                                Layout.fillWidth: true
                                text: modelData.desc || "Instantánea del sistema"
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }
                            Txt {
                                Layout.fillWidth: true
                                text: modelData.date + " · " + modelData.kind
                                color: Theme.fgMuted
                                font.pixelSize: Theme.textSmall
                            }
                        }
                        PillButton {
                            icon: "restore"
                            text: "Restaurar"
                            enabled_: !page.rollbackBusy
                            onClicked: page.confirmSnapId = modelData.id
                        }
                    }
                }
            }
        }
    }

    // ---- Juegos y gráfica dedicada (ribbit steam dgpu)
    Process {
        id: steamProc
        property string _out: ""
        command: ["ribbit", "steam", "dgpu"]
        stdout: StdioCollector { onStreamFinished: steamProc._out += text }
        stderr: StdioCollector { onStreamFinished: steamProc._out += (steamProc._out ? "\n" : "") + text }
        onExited: (code) => {
            page.steamBusy = false;
            page.steamErr = code !== 0;
            const clean = steamProc._out.replace(/\x1b\[[0-9;]*m/g, "").trim();
            page.steamMsg = clean.split(/\r?\n/).find(l => l.trim().length > 0) || (code === 0 ? "Steam configurado para usar la gráfica dedicada." : "No se pudo aplicar en este equipo.");
        }
    }

    Group {
        title: "Juegos y gráfica dedicada"
        help: "Configura el lanzador de Steam para usar la GPU dedicada automáticamente en portátiles híbridos (ribbit steam dgpu)."
        icon: "sports_esports"

        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            Txt {
                Layout.fillWidth: true
                text: page.steamConfirm ? "¿Confirmas aplicar el perfil de gráfica dedicada a Steam?" : "Aplica las variables de PRIME/dGPU al acceso directo de Steam."
                color: page.steamConfirm ? Theme.tertiary : Theme.fgMuted
                wrapMode: Text.WordWrap
                maximumLineCount: 2
            }
            PillButton {
                visible: !page.steamConfirm
                icon: "memory"
                text: page.steamBusy ? "Aplicando…" : "Configurar Steam dGPU"
                enabled_: !page.steamBusy
                onClicked: page.steamConfirm = true
            }
            PillButton {
                visible: page.steamConfirm
                icon: "check"
                text: "Confirmar"
                primary: true
                enabled_: !page.steamBusy
                onClicked: page.runSteamDgpu()
            }
            PillButton {
                visible: page.steamConfirm
                icon: "close"
                text: "Cancelar"
                onClicked: page.steamConfirm = false
            }
        }

        Rectangle {
            visible: page.steamMsg !== ""
            Layout.fillWidth: true
            implicitHeight: steamMsgTxt.implicitHeight + 20
            radius: Theme.radiusSmall
            color: Theme.alpha(page.steamErr ? Theme.error : Theme.primary, 0.12)
            border.width: 1; border.color: Theme.alpha(page.steamErr ? Theme.error : Theme.primary, 0.35)
            Txt {
                id: steamMsgTxt
                anchors.fill: parent; anchors.margins: 10
                text: page.steamMsg
                wrapMode: Text.WordWrap
                maximumLineCount: 3
            }
        }
    }
}
