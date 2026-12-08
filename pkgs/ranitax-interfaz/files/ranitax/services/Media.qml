pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

// Reproductor que se muestra (isla y barra): estable al cambiar de canción.
// Al pasar de pista, YouTube/LibreWolf manda varios cambios seguidos (pausa breve, título vacío, el anterior otra vez):
// la elección y los datos de la pista se confirman tras 400 ms sin cambios, se queda con el que está sonando
// (PlaybackStatus == Playing) e ignora títulos vacíos o repetidos.
Singleton {
    id: root

    // el que suena ahora; si sigue sonando el elegido, se mantiene aunque otro empiece
    readonly property var candidate: {
        const list = Mpris.players.values;
        if (player && list.indexOf(player) >= 0 && player.isPlaying) return player;
        return list.find(p => p.isPlaying) ?? null;
    }
    property var player: null
    onCandidateChanged: settle.restart()
    Timer {
        id: settle
        interval: 400
        onTriggered: {
            if (root.candidate !== root.player) root.player = root.candidate;
            root.commitTrack();
        }
    }

    // datos de la pista confirmados
    property string title: ""
    property string artist: ""
    property string artUrl: ""          // lo que se muestra: archivo local si la carátula era remota (https)
    readonly property string rawTitle: player?.trackTitle ?? ""
    readonly property string rawArtist: player?.trackArtist ?? ""
    readonly property string rawArt: player?.trackArtUrl ?? ""
    onRawTitleChanged: trackTimer.restart()
    onRawArtistChanged: trackTimer.restart()
    onRawArtChanged: trackTimer.restart()
    // un solo manejador: QML no admite dos para la misma señal en un objeto (Media no cargaba)
    onPlayerChanged: {
        position = player ? player.position : 0;
        commitTrack();
    }
    Timer { id: trackTimer; interval: 400; onTriggered: root.commitTrack() }

    // ---------------------------------------------------- progreso y búsqueda (scrubber de la isla)
    readonly property bool canSeek: player?.canSeek ?? false
    readonly property real length: player?.length ?? 0
    // posición en segundos; se sondea cada segundo solo mientras hay reproductor (coste mínimo)
    property real position: 0
    Timer {
        running: root.player !== null
        interval: 1000
        repeat: true
        triggeredOnStart: true
        onTriggered: root.position = root.player ? root.player.position : 0
    }
    // lleva la reproducción a una fracción 0..1 de la pista
    function seekFraction(frac: real): void {
        if (player && player.canSeek && player.length > 0) {
            player.position = Math.max(0, Math.min(1, frac)) * player.length;
            root.position = player.position;
        }
    }

    function commitTrack(): void {
        if (!player) { title = ""; artist = ""; artUrl = ""; _artSource = ""; return; }
        if (rawTitle === "") return;
        if (title !== rawTitle) title = rawTitle;
        if (artist !== rawArtist) artist = rawArtist;
        if (_artSource !== rawArt) resolveArt(rawArt);
    }

    // ------------------------------------------------------------ carátula
    // YouTube Music (navegador) manda la carátula como URL https://. Se baja una vez a una caché local
    // (~/.cache/ranitax/caratulas) y se usa el archivo: Image no siempre carga la URL remota directo.
    // Solo si de verdad viene vacía se usa el ícono de respaldo.
    property string _artSource: ""
    readonly property string artCache: (Quickshell.env("XDG_CACHE_HOME") || (Quickshell.env("HOME") + "/.cache")) + "/ranitax/caratulas"
    function resolveArt(url: string): void {
        _artSource = url;
        if (!url) { artUrl = ""; return; }
        if (!/^https?:\/\//i.test(url)) { artUrl = url; return; }
        const file = artCache + "/" + Qt.md5(url) + ".img";
        artUrl = url;                               // mientras baja se intenta directo
        artProc.url = url;
        artProc.file = file;
        artProc.running = false;
        artProc.running = true;
    }
    Process {
        id: artProc
        property string url: ""
        property string file: ""
        command: ["sh", "-c",
                  "mkdir -p \"$(dirname \"$2\")\" || exit 1; "
                  + "if [ ! -s \"$2\" ]; then curl -fsL --max-time 10 -o \"$2.tmp\" \"$1\" && mv -f \"$2.tmp\" \"$2\"; fi; "
                  + "rm -f \"$2.tmp\"; "
                  + "ls -1t \"$(dirname \"$2\")\" 2>/dev/null | tail -n +61 | sed \"s|^|$(dirname \"$2\")/|\" | xargs -r rm -f; "
                  + "[ -s \"$2\" ]", "sh", url, file]
        onExited: code => {
            if (code === 0 && root._artSource === artProc.url) root.artUrl = "file://" + artProc.file;
        }
    }
}
