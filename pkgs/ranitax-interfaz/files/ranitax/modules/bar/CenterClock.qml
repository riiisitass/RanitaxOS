import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

// Reloj central de la barra superior: la hora grande y la fecha a su lado, en una píldora.
// Se usa cuando la isla está apagada (con la isla, el reloj central es la propia isla).
// Al tocarlo abre el calendario debajo, centrado.
BarGroup {
    id: root

    SystemClock {
        id: clock
        precision: Settings.clock.showSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }

    BarSegment {
        padH: 16
        active: Shell.calendarOpen && Shell.calendarAnchor === "center"
        tone: Theme.primary
        neutral: false
        onClicked: Shell.toggleCalendar("center")

        Txt {
            Layout.maximumWidth: 140
            text: Qt.formatDateTime(clock.date, (Settings.clock.format24h ? "HH:mm" : "h:mm")
                + (Settings.clock.showSeconds ? ":ss" : "") + (Settings.clock.format24h ? "" : " AP"))
            font.pixelSize: Theme.textLarge + 1
            font.weight: Font.DemiBold
            font.features: ({ "tnum": 1 })
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
        }
        Rectangle {
            visible: Settings.clock.showDate
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: 4
            implicitHeight: 4
            radius: 2
            color: Theme.primary
        }
        Txt {
            visible: Settings.clock.showDate
            Layout.maximumWidth: 140
            text: clock.date.toLocaleDateString(Theme.locale, "ddd d MMM")
            color: Theme.fgMuted
            font.weight: Font.Medium
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
        }
    }
}
