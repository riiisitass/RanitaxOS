pragma Singleton
// RanitaxOS: servidor de notificaciones (reemplaza a swaync). Guarda el historial para el centro de control
// y decide cuáles salen como ventanita emergente (no salen en "No molestar", salvo las críticas).
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

Singleton {
    id: notifs

    property bool noMolestar: false
    property var emergentes: []
    readonly property var historial: servidor.trackedNotifications.values
    readonly property int cantidad: historial.length

    function quitarEmergente(n) {
        emergentes = emergentes.filter(x => x !== n);
    }

    function borrarTodo() {
        for (const n of historial.slice())
            n.dismiss();
        emergentes = [];
    }

    function icono(n) {
        if (!n)
            return "";
        if (n.image)
            return n.image;
        if (n.appIcon)
            return n.appIcon.startsWith("/") || n.appIcon.startsWith("file:") ? n.appIcon : Quickshell.iconPath(n.appIcon, true);
        return "";
    }

    NotificationServer {
        id: servidor
        keepOnReload: false
        actionsSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: n => {
            n.tracked = true;
            if (!notifs.noMolestar || n.urgency === NotificationUrgency.Critical)
                notifs.emergentes = [n].concat(notifs.emergentes).slice(0, 4);
        }
    }
}
