pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// Servidor de notificaciones: historial y ventanas emergentes.
Singleton {
    id: root

    readonly property var list: server.trackedNotifications.values
    readonly property int count: list.length
    property list<Notification> popups: []
    readonly property bool dnd: Settings.notifications.dnd

    // Símbolo Material para el recuadro del ícono: el que pide la notificación (hint x-ranitax-icon) o uno por app
    function symbolFor(n: Notification): string {
        if (!n) return "notifications";
        const h = n.hints ?? {};
        if (h["x-ranitax-icon"]) return String(h["x-ranitax-icon"]);
        if (n.appName === "ribbit") return "memory";
        return "notifications";
    }
    function hasSymbol(n: Notification): bool {
        return !!n && !!(n.hints ?? {})["x-ranitax-icon"];
    }

    function dismissPopup(n: Notification): void {
        popups = popups.filter(p => p !== n);
    }

    function clearAll(): void {
        for (const n of list.slice())
            n.dismiss();
        popups = [];
    }

    NotificationServer {
        id: server

        keepOnReload: false
        actionsSupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: n => {
            // ROG Control Center / supergfx emiten ráfagas "dGPU status change" o "GPU mode" al despertar/dormir RTD3.
            if (/rog control|supergfx/i.test(n.appName || "") && /dgpu status|gpu mode/i.test(n.summary || "")) {
                n.dismiss();
                return;
            }
            n.tracked = true;
            if ((!root.dnd && !Shell.gameMode) || n.urgency === NotificationUrgency.Critical) {
                let stack = [n, ...root.popups];
                // Agrupar por app (Personalizar → Notificaciones): solo la más reciente de cada app queda como
                // emergente; las anteriores salen del apilado pero siguen en el historial del centro de control.
                if (Settings.notifications.group ?? true) {
                    const seen = {};
                    stack = stack.filter(p => {
                        const key = p.appName || "";
                        if (seen[key]) return false;
                        seen[key] = true;
                        return true;
                    });
                }
                root.popups = stack.slice(0, 5);
                Sounds.play("notification");
            }
            n.closed.connect(() => root.dismissPopup(n));
        }
    }
}
