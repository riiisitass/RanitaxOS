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
}
