import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import qs.services
import qs.components

// Cápsula de vidrio con la música bajo la hora de la pantalla de bloqueo: carátula, título, artista y
// anterior / pausa / siguiente. El tinte ambiental es la carátula reducida a 12×12 y estirada (se ve
// desenfocada sin MultiEffect); en VirtualBox (lowPower) va sin él.
Rectangle {
    id: pill
    property bool lowPower: false
    readonly property var player: Media.player ?? Mpris.players.values[0] ?? null
    readonly property bool main: !!player && player === Media.player
    readonly property string art: main ? Media.artUrl : (player?.trackArtUrl ?? "")
    readonly property string title: (main ? Media.title : player?.trackTitle) || "Sin título"
    readonly property string artist: (main ? Media.artist : player?.trackArtist) || player?.identity || ""

    implicitWidth: 440
    implicitHeight: 76
    radius: height / 2
    color: Theme.alpha(Theme.surfaceContainer, 0.62)
    clip: true

    Image {
        anchors.fill: parent
        visible: !pill.lowPower && pill.art !== "" && status === Image.Ready
        source: pill.lowPower ? "" : pill.art
        sourceSize: Qt.size(12, 12)
        fillMode: Image.Stretch
        smooth: true
        asynchronous: true
        opacity: 0.38
    }
    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Theme.alpha(Theme.surface, 0.1) }
            GradientStop { position: 1; color: Theme.alpha(Theme.surface, 0.45) }
        }
    }
    GlassRim { anchors.fill: parent; radius: pill.radius }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10; anchors.rightMargin: 12
        spacing: 12
        Rectangle {
            implicitWidth: 56; implicitHeight: 56; radius: 28
            color: Theme.surfaceHigh
            clip: true
            Image {
                id: cover
                anchors.fill: parent
                source: pill.art
                sourceSize: Qt.size(112, 112)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
            Icon { anchors.centerIn: parent; visible: cover.status !== Image.Ready; text: "music_note"; size: 24; color: Theme.fgMuted }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Txt {
                Layout.fillWidth: true
                text: pill.title
                font.weight: Font.Bold
                color: Theme.fg
                elide: Text.ElideRight; maximumLineCount: 1
                verticalAlignment: Text.AlignVCenter
            }
            Txt {
                Layout.fillWidth: true
                visible: text !== ""
                text: pill.artist
                font.pixelSize: Theme.textSmall
                color: Theme.fgMuted
                elide: Text.ElideRight; maximumLineCount: 1
                verticalAlignment: Text.AlignVCenter
            }
        }
        Repeater {
            model: [
                { i: "skip_previous", big: false, run: () => pill.player?.previous() },
                { i: pill.player?.isPlaying ? "pause" : "play_arrow", big: true, run: () => pill.player?.togglePlaying() },
                { i: "skip_next", big: false, run: () => pill.player?.next() },
            ]
            Rectangle {
                id: ctl
                required property var modelData
                implicitWidth: modelData.big ? 44 : 36; implicitHeight: implicitWidth; radius: implicitWidth / 2
                color: modelData.big ? Theme.primary : ctlMa.containsMouse ? Theme.surfaceHighest : "transparent"
                Behavior on color { ColorAnimation { duration: Theme.animFast } }
                Icon { anchors.centerIn: parent; text: ctl.modelData.i; size: ctl.modelData.big ? 24 : 22; fill: 1; color: ctl.modelData.big ? Theme.primaryFg : Theme.fg }
                MouseArea { id: ctlMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ctl.modelData.run() }
            }
        }
    }
}
