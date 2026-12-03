// RanitaxOS: chuleta de atajos de teclado (Super+F1), como la de Pop!_OS o GNOME.
import QtQuick
import QtQuick.Layouts
import Quickshell

Capa {
    id: atajos
    nombre: "atajos"
    atenuado: 0.5

    readonly property var grupos: [
        { t: "Lo básico", l: [
            ["Super", "Aplicaciones"], ["Super + Enter", "Terminal"], ["Super + E", "Archivos"],
            ["Super + B", "Navegador"], ["Super + I", "Centro de control"], ["Super + N", "Notificaciones"],
            ["Super + X", "Apagar, reiniciar…"], ["Super + L", "Bloquear"], ["Super + F1", "Esta ayuda"] ] },
        { t: "Ventanas", l: [
            ["Super + Q", "Cerrar ventana"], ["Super + F", "Pantalla completa"], ["Super + T", "Flotante / mosaico"],
            ["Super + flechas", "Moverse entre ventanas"], ["Alt + Tab", "Cambiar de ventana"],
            ["Super + arrastrar", "Mover ventana"], ["Super + clic der.", "Cambiar tamaño"] ] },
        { t: "Escritorios", l: [
            ["Super + 1…9", "Ir al escritorio"], ["Super + Shift + 1…9", "Llevar la ventana"],
            ["3 dedos ↔", "Cambiar de escritorio"], ["Rueda en la barra", "Siguiente / anterior"] ] },
        { t: "Utilidades", l: [
            ["Super + V", "Portapapeles"], ["Super + .", "Emojis"], ["Super + W", "Fondo de pantalla"],
            ["Impr Pant", "Captura de una zona"], ["Shift + Impr Pant", "Pantalla completa"],
            ["Super + Shift + S", "Capturar y anotar"], ["Fn + F5 (ASUS)", "Perfil de ventilador"] ] }
    ]

    Tarjeta {
        anchors.centerIn: parent
        width: Math.min(980, atajos.width - 80)
        height: rejilla.implicitHeight + 110
        opacity: atajos.progreso
        scale: 0.94 + 0.06 * atajos.progreso
        radius: 28

        Texto {
            x: 30
            y: 26
            text: "󰌌  Atajos de teclado"
            tam: 20
            font.weight: Font.DemiBold
            color: Tema.blanco
        }

        GridLayout {
            id: rejilla
            x: 30
            y: 76
            width: parent.width - 60
            columns: 2
            columnSpacing: 36
            rowSpacing: 22

            Repeater {
                model: atajos.grupos
                ColumnLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    spacing: 7
                    Texto { text: modelData.t; color: Tema.verde; font.weight: Font.DemiBold; tam: 14 }
                    Repeater {
                        model: modelData.l
                        RowLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: 10
                            Rectangle {
                                Layout.preferredWidth: tecla.implicitWidth + 18
                                Layout.preferredHeight: 26
                                radius: 8
                                color: Tema.superficie
                                border.width: 1
                                border.color: Tema.superficie2
                                Texto {
                                    id: tecla
                                    anchors.centerIn: parent
                                    text: modelData[0]
                                    tam: 12
                                    font.family: "JetBrainsMono Nerd Font"
                                    color: Tema.blanco
                                }
                            }
                            Texto { Layout.fillWidth: true; text: modelData[1]; color: Tema.texto2 }
                        }
                    }
                }
            }
        }
    }
}
