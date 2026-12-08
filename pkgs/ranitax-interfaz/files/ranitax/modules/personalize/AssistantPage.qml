import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// Asistente con IA local (services/Assistant.qml). Apagado no corre ningún proceso; encendido, el motor
// solo se levanta mientras el panel está en uso, nunca en el Modo Juego.
ColumnLayout {
    id: page
    spacing: 16

    Component.onCompleted: if (Settings.ai.enabled) Assistant.refreshStatus()
    Connections {
        target: Settings.ai
        function onEnabledChanged() { if (Settings.ai.enabled) Assistant.refreshStatus(); }
    }

    Group {
        title: "Asistente con IA local"
        help: "Un chat que funciona sin internet, en tu equipo. Lo que escribes no sale de aquí: el motor solo escucha en 127.0.0.1."
        icon: "neurology"

        OptionRow {
            title: "Activar el asistente"; icon: "power_settings_new"
            help: "Aparece en el menú Ranitax y con Super + Shift + A. Apagado no gasta memoria ni procesador."
            Toggle { checked: Settings.ai.enabled; onToggled: c => Settings.set("ai", "enabled", c) }
        }
        OptionRow {
            visible: Settings.ai.enabled && Assistant.statusLoaded
            title: "Tu equipo"; icon: "memory"
            help: "Motor: " + (Assistant.engine !== "" ? Assistant.engine : "sin instalar (se usará " + Assistant.enginePkg + ")")
                  + ". El modelo se elige según la memoria y la gráfica."
            Txt {
                Layout.maximumWidth: 220
                text: Assistant.ramGb + " GB · " + (Assistant.gpu === "ninguna" ? "sin gráfica dedicada" : Assistant.gpu)
                      + (Assistant.vramGb > 0 ? " " + Assistant.vramGb + " GB" : "")
                color: Theme.fgMuted
            }
        }
        OptionRow {
            visible: Settings.ai.enabled && Assistant.statusLoaded
            title: "Modelo recomendado"; icon: "recommend"
            help: Assistant.recModel === "ninguno" ? Assistant.recWhy
                  : Assistant.recWhy + " Usa memoria solo mientras responde y la libera a los 5 minutos sin uso."
            Txt {
                Layout.maximumWidth: 220
                text: Assistant.recModel === "ninguno" ? "Ninguno" : Assistant.recModel + " · " + Assistant.recSize + " GB"
                color: Theme.fgMuted
            }
        }
        OptionRow {
            visible: Settings.ai.enabled && Assistant.ready && Assistant.models.length > 0
            title: "Modelos descargados"; icon: "inventory_2"
            help: Assistant.models.map(m => m.name + " (" + m.size.toFixed(1) + " GB)").join(" · ")
            Txt {
                Layout.maximumWidth: 220
                text: Assistant.models.length === 1 ? Assistant.models[0].name : Assistant.models.length + " modelos"
                color: Theme.fgMuted
            }
        }
        RowLayout {
            Layout.topMargin: 4
            visible: Settings.ai.enabled
            spacing: 8
            PillButton {
                icon: "chat"
                text: "Abrir el asistente"
                strong: true
                onClicked: { Shell.personalizeOpen = false; Shell.toggleAssistant(); }
            }
            PillButton {
                visible: Assistant.ready && Assistant.model !== ""
                icon: "delete"
                danger: true
                text: "Borrar " + Assistant.model
                onClicked: Assistant.remove(Assistant.model)
            }
        }
    }

    Group {
        title: "Privacidad"
        help: "Cómo comprobar que el asistente no usa la red."
        icon: "shield_lock"

        OptionRow {
            title: "Solo en este equipo"; icon: "wifi_off"
            help: "ranitax-ia solo se conecta a 127.0.0.1 y el motor escucha ahí. Internet se usa únicamente cuando tú instalas el motor o descargas un modelo."
        }
        OptionRow {
            title: "Auditarlo tú"; icon: "terminal"
            help: "Con el asistente respondiendo, ejecuta «ranitax-ia auditar» en una terminal: lista las conexiones del motor y avisa si alguna sale del equipo."
        }
    }
}
