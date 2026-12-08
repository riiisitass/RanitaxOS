import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services

// Calendario de un mes (lunes primero) con flechas, botón «hoy» y el día de hoy marcado.
// Lo usan el widget «Calendario» del escritorio y el desplegable de la fecha de la barra.
ColumnLayout {
    id: root
    property int monthOffset: 0
    property int cell: 32                       // alto de cada día
    readonly property date base: { const d = new Date(clock.date); d.setDate(1); d.setMonth(d.getMonth() + root.monthOffset); return d; }

    spacing: 8

    SystemClock { id: clock; precision: SystemClock.Minutes }

    RowLayout {
        Layout.fillWidth: true
        spacing: 4
        Txt {
            Layout.fillWidth: true
            text: { const t = Theme.locale.toString(root.base, "MMMM yyyy"); return t.charAt(0).toUpperCase() + t.slice(1); }
            font.weight: Font.Bold; font.pixelSize: Theme.textNormal + 1
            elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
        }
        IconButton { icon: "chevron_left"; iconSize: 18; implicitWidth: 36; implicitHeight: 36; tooltip: "Mes anterior"; onClicked: root.monthOffset-- }
        IconButton { icon: "today"; iconSize: 18; implicitWidth: 36; implicitHeight: 36; tooltip: "Hoy"; visible: root.monthOffset !== 0; onClicked: root.monthOffset = 0 }
        IconButton { icon: "chevron_right"; iconSize: 18; implicitWidth: 36; implicitHeight: 36; tooltip: "Mes siguiente"; onClicked: root.monthOffset++ }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: 7
        rowSpacing: 2; columnSpacing: 2
        Repeater {
            model: ["L", "M", "M", "J", "V", "S", "D"]
            Txt {
                required property string modelData
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                text: modelData; color: Theme.fgMuted; font.pixelSize: Theme.textSmall; font.weight: Font.Bold
                elide: Text.ElideRight
            }
        }
        Repeater {
            // 6 semanas desde el lunes de la semana del día 1
            model: 42
            Rectangle {
                id: day
                required property int index
                readonly property date d: { const b = new Date(root.base); const lead = (b.getDay() + 6) % 7; b.setDate(1 - lead + index); return b; }
                readonly property bool inMonth: d.getMonth() === root.base.getMonth()
                readonly property bool today: d.toDateString() === clock.date.toDateString()
                Layout.fillWidth: true
                implicitHeight: root.cell
                radius: Theme.radiusSmall
                color: today ? Theme.primary : "transparent"
                Txt {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    text: day.d.getDate()
                    color: day.today ? Theme.primaryFg : day.inMonth ? Theme.fg : Theme.alpha(Theme.fgMuted, 0.5)
                    font.weight: day.today ? Font.Bold : Font.Normal
                    font.pixelSize: Theme.textSmall + 1
                    elide: Text.ElideRight
                }
            }
        }
    }
}
