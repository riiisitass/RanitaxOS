import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

Item {
    id: root
    property bool compact: false
    property bool hideTime: false        // la hora ya se ve en otro lado (la isla): solo la fecha
    property bool showDateIcon: false
    property bool clickable: true        // dentro de un tramo de la barra el clic lo maneja el tramo
    readonly property bool dateShown: !compact && Settings.clock.showDate
    visible: !hideTime || dateShown
    implicitWidth: row.implicitWidth + 14
    implicitHeight: 34

    SystemClock {
        id: clock
        precision: Settings.clock.showSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 7

        Icon {
            visible: root.showDateIcon && root.dateShown && root.hideTime
            text: "calendar_today"
            size: 14
            color: Theme.primary
        }
        Txt {
            visible: !root.hideTime
            text: Qt.formatDateTime(clock.date, (Settings.clock.format24h ? "HH:mm" : "h:mm") + (Settings.clock.showSeconds ? ":ss" : "")
                + (Settings.clock.format24h ? "" : " AP"))
            font.pixelSize: Theme.textNormal + 1
            font.weight: Font.Bold
        }
        Txt {
            visible: root.dateShown
            text: clock.date.toLocaleDateString(Theme.locale, "ddd d MMM")
            font.weight: root.showDateIcon ? Font.Medium : Font.Normal
            color: root.showDateIcon ? Theme.fg : Theme.fgMuted
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.clickable
        cursorShape: Qt.PointingHandCursor
        // la fecha abre su calendario al lado (el panel del medio se abre desde la isla o desde el calendario)
        onClicked: Shell.toggleCalendar("right")
    }
}
