import QtQuick
import QtQuick.Layouts
import qs.services

// Separador fino entre tramos de una misma píldora de la barra (BarGroup).
Rectangle {
    Layout.alignment: Qt.AlignVCenter
    Layout.leftMargin: 2
    Layout.rightMargin: 2
    implicitWidth: 1
    implicitHeight: 16
    color: Theme.alpha(Theme.fg, 0.12)
}
