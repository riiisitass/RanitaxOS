// Texto con la letra de la interfaz.
import QtQuick

Text {
    property real tam: 13
    font.family: Tema.fuente
    font.pixelSize: tam
    color: Tema.texto
    verticalAlignment: Text.AlignVCenter
    elide: Text.ElideRight
}
