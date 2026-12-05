pragma Singleton

import QtQuick
import Quickshell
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
    property string artUrl: ""
    readonly property string rawTitle: player?.trackTitle ?? ""
    readonly property string rawArtist: player?.trackArtist ?? ""
    readonly property string rawArt: player?.trackArtUrl ?? ""
    onRawTitleChanged: trackTimer.restart()
    onRawArtistChanged: trackTimer.restart()
    onRawArtChanged: trackTimer.restart()
    onPlayerChanged: commitTrack()
    Timer { id: trackTimer; interval: 400; onTriggered: root.commitTrack() }

    function commitTrack(): void {
        if (!player) { title = ""; artist = ""; artUrl = ""; return; }
        if (rawTitle === "") return;
        if (title !== rawTitle) title = rawTitle;
        if (artist !== rawArtist) artist = rawArtist;
        if (artUrl !== rawArt) artUrl = rawArt;
    }
}
