import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services
import qs.components

// Barra de tareas abajo, limpia y centrada:
// Inicio y Buscar, apps fijadas y abiertas. Encima se dibujan el nombre de la app
// al pasar el mouse y el menú del clic derecho (en la misma superficie).
// Personalizar elige: flotante o pegada, apps centradas o a la izquierda, tamaño,
// ocultar automáticamente y el modo «una sola barra» (con bandeja, hora y apagado).
Variants {
    model: Quickshell.screens

    PanelWindow {
        id: dock

        required property ShellScreen modelData
        // se esconde con juegos o videos a pantalla completa
        readonly property bool shown: !(Wm.active?.fullscreen ?? false)

        // Aspecto (Personalizar)
        // Arriba: siempre como «una sola barra» (la barra superior de información se quita)
        readonly property bool top: !Serp.on && Settings.dock.position === "top"
        readonly property bool single: !Serp.on && (Settings.layout.style === "single" || top)
        // Forma (Personalizar → Barra de tareas): flotante, pegada o dock; «auto» = la del estilo
        readonly property string shape: Serp.on ? "auto" : (Settings.dock.shape ?? "auto")
        readonly property bool floating: shape === "auto" ? (Serp.on || Atomic.on || Settings.dock.floating)
                                                          : (shape !== "attached" || Atomic.on)
        readonly property bool full: shape === "auto" ? (single || !floating) : shape !== "dock"   // ocupa todo el ancho
        // Fondo: transparencia elegida (0 = solo los íconos) o la del vidrio
        readonly property real bgOpacity: (Settings.dock.opacity ?? -1) >= 0 ? Settings.dock.opacity
                                                                            : Math.min(0.97, Theme.glassOpacity("dock") + 0.04)
        readonly property bool clear: bgOpacity < 0.05 && !Atomic.on

        // Elementos y su orden: los de antes de «apps» van a la izquierda (o al centro con las apps), los de
        // después a la derecha. Los que falten en la lista guardada se agregan al final.
        readonly property var allIds: ["start", "search", "apps", "weather", "sysmon", "tray", "clock", "desktop"]
        readonly property var order: {
            const o = (Settings.dock.order ?? []).filter(id => allIds.includes(id));
            for (const id of allIds) if (!o.includes(id)) o.push(id);
            return o;
        }
        function shows(id: string): bool {
            switch (id) {
            case "start": return Settings.dock.showStart && !Serp.on;
            case "search": return Settings.dock.showSearch && !Serp.on;
            case "apps": return true;
            case "tray": return single;
            case "clock": return single && (Settings.dock.showClock ?? true);
            case "weather": return (Settings.dock.showWeather ?? false) && !Serp.on;
            case "sysmon": return (Settings.dock.showSysmon ?? false) && !Serp.on;
            case "desktop": return (Settings.dock.showDesktop ?? false) && !Serp.on;
            }
            return false;
        }
        readonly property var leftIds: {
            const a = order.slice(0, order.indexOf("apps") + 1).filter(id => shows(id));
            if (a.length > 1) a.splice(a.length - 1, 0, "sep");          // línea antes de las apps
            return a;
        }
        readonly property var rightIds: order.slice(order.indexOf("apps") + 1).filter(id => shows(id))
        property var taskbar: null
        readonly property int barH: Math.round(56 * Theme.dockScale)
        readonly property int gap: floating ? 10 : 0
        readonly property bool alignLeft: !Serp.on && Settings.dock.align === "left"
        // Ocultar automáticamente: se asoma al llevar el mouse al borde de abajo
        readonly property bool autohide: Settings.dock.autohide
        // Ocultado inteligente: con ventanas flotantes la barra no reserva espacio y se esconde sola cuando la
        // ventana activa de esta pantalla está maximizada (así no le quita alto a LibreWolf maximizado)
        readonly property bool intelli: (Settings.dock.intellihide ?? true) && !Settings.windows.tiling
        readonly property bool covered: intelli && !dock.top && !!Wm.active && (Wm.active.maximized || Wm.active.fullscreen)
                                        && (Wm.active.screens?.[0]?.name ?? "") === (modelData?.name ?? "")
        property bool hovering: false
        readonly property bool revealed: (!autohide && !covered) || hovering || popup || Shell.launcherOpen

        // Estado del globo (nombre o lista de ventanas) y del menú contextual
        property var hoverGroup: null
        property Item hoverItem: null
        property var menuGroup: null
        property Item menuItem: null
        function closeMenu(): void { menuGroup = null; menuItem = null; }
        function scheduleHide(): void { hideTimer.restart(); }
        function cancelHide(): void { hideTimer.stop(); }

        readonly property bool allowed: Shell.showChromeOn(modelData)

        screen: modelData
        visible: allowed && (shown || card.opacity > 0.01)
        WlrLayershell.namespace: "ranitax-dock"
        WlrLayershell.layer: WlrLayer.Top
        anchors { bottom: !dock.top; top: dock.top; left: true; right: true }
        // La ventana tiene SIEMPRE el mismo alto (cambiarlo hacía que la barra saltara
        // un instante hacia arriba al mostrar el globo). Lo transparente no se come
        // los clics: la máscara de abajo solo deja pasar el mouse a la barra, el globo
        // y el menú.
        readonly property bool popup: (hoverGroup !== null && hoverItem !== null) || menuGroup !== null
        implicitHeight: 360
        exclusiveZone: allowed && shown && !autohide && !intelli ? barH + gap : 0
        color: "transparent"
        mask: Region {
            item: dock.menuGroup !== null ? catcher : dock.revealed ? cardArea : peek
            Region { item: dock.popup && dock.menuGroup === null ? bubble : null }
            Region { item: dock.popup && dock.menuGroup === null ? bridge : null }
        }

        // Zona de clics de la barra: la misma caja que la tarjeta pero SIN su animación.
        // La máscara no se recalcula cuando cambia un transform: si usara la tarjeta,
        // al desactivar «Ocultar automáticamente» quedaba calculada con la barra abajo,
        // fuera de la pantalla, y los clics no llegaban a las apps.
        Item {
            id: cardArea
            x: card.x
            y: card.y
            width: card.width
            height: card.height
        }

        // franja invisible de 3 px para asomar la barra oculta
        Item {
            id: peek
            anchors.left: parent.left
            anchors.right: parent.right
            y: dock.top ? 0 : parent.height - height
            height: 3
            // al asomarse, se vuelve a esconder sola salvo que el mouse suba a la barra
            HoverHandler { onHoveredChanged: if (hovered) { dock.hovering = true; revealTimer.interval = 1500; revealTimer.restart(); } }
        }
        Timer {
            id: revealTimer
            interval: 700
            onTriggered: dock.hovering = false
        }

        // Para probar sin mouse: qs ipc call dock hover|menu <n>
        IpcHandler {
            target: "dock"
            enabled: Shell.isPrimaryScreen(dock.modelData)
            function hover(i: int): void { const b = dock.taskbar?.buttonAt(i); dock.hoverItem = b; dock.hoverGroup = b?.g ?? null; }
            function menu(i: int): void { const b = dock.taskbar?.buttonAt(i); dock.menuItem = b; dock.menuGroup = b?.g ?? null; }
            function click(i: int): void { dock.taskbar?.buttonAt(i)?.clicked(); }
            function launch(i: int): void { dock.taskbar?.buttonAt(i)?.middleClicked(); }
            function clear(): void { dock.closeMenu(); dock.hoverGroup = null; dock.hoverItem = null; }
        }

        // Clic fuera del menú: lo cierra
        MouseArea {
            id: catcher
            anchors.fill: parent
            visible: dock.menuGroup !== null
            onClicked: dock.closeMenu()
        }

        Card {
            id: card
            // posición vertical calculada (sin cambiar anclajes: al pasar de arriba a abajo quedaban los dos
            // un instante y la barra se estiraba)
            y: dock.top ? dock.gap : parent.height - height - dock.gap
            x: dock.full ? dock.gap : (parent.width - width) / 2
            width: dock.full ? parent.width - 2 * dock.gap : row.implicitWidth + (rightRow.visible ? rightRow.implicitWidth + 10 : 0) + 16
            height: dock.barH
            radius: dock.floating ? Math.round(20 * Theme.dockScale) * Theme.radius / 16 : 0
            color: Theme.alpha(Theme.panelBase, dock.bgOpacity)
            border.width: dock.floating && !dock.clear ? 1 : 0
            opacity: dock.shown ? 1 : 0
            transform: Translate {
                y: dock.shown && dock.revealed ? 0 : (dock.top ? -1 : 1) * (dock.barH + dock.gap + 6)
                Behavior on y { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
            }
            Behavior on opacity { NumberAnimation { duration: Theme.anim } }
            Behavior on width { enabled: !dock.full; NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }

            HoverHandler {
                onHoveredChanged: {
                    if (hovered) { revealTimer.stop(); dock.hovering = true; }
                    else { revealTimer.interval = 700; revealTimer.restart(); }
                }
            }

            // línea del borde cuando está pegada
            Rectangle {
                visible: !dock.floating && !dock.clear
                y: dock.top ? parent.height - height : 0
                width: parent.width
                height: 1
                color: Theme.alpha(Theme.fg, 0.08)
            }

            AccentLine {
                visible: dock.floating && !dock.clear
                accent: Shell.tint(0, Theme.primary)
                opacity: 0.55
                Behavior on accent { ColorAnimation { duration: 900 } }
            }

            // Cada elemento de la barra (en el orden de Personalizar)
            component Item_: Loader {
                required property string modelData
                Layout.alignment: Qt.AlignVCenter
                sourceComponent: ({ start: cStart, search: cSearch, sep: cSep, apps: cApps, tray: cTray,
                                    clock: cClock, weather: cWeather, sysmon: cSysmon, desktop: cDesktop })[modelData] ?? null
                // la lista de apps necesita la ventana (globos, menú); aquí «dock» es la ventana
                onLoaded: if (modelData === "apps") { item.dock = dock; dock.taskbar = item; }
            }
            Component {
                id: cStart
                DockButton {
                    tip: "Inicio"
                    active: Shell.launcherOpen && !Shell.clipboardMode
                    onClicked: Shell.toggleLauncher(false)
                    Image {
                        anchors.centerIn: parent
                        width: Math.round((Theme.startMono ? 26 : 28) * Theme.dockScale); height: width
                        source: Theme.startMark
                        sourceSize: Qt.size(64, 64)
                        scale: parent.hovered ? 1.12 : 1
                        Behavior on scale { NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutBack } }
                        // la silueta blanca toma el color del texto (oscura en modo claro)
                        layer.enabled: Theme.startMono
                        layer.effect: MultiEffect { colorization: 1; colorizationColor: Theme.fg }
                    }
                }
            }
            Component {
                id: cSearch
                DockButton {
                    tip: "Buscar"
                    onClicked: Shell.toggleLauncher(false)
                    Icon { anchors.centerIn: parent; text: "search"; size: Math.round(24 * Theme.dockScale); color: Theme.fg }
                }
            }
            Component {
                id: cSep
                Item {
                    implicitWidth: 9; implicitHeight: 28
                    Rectangle { anchors.centerIn: parent; width: 1; height: 28; color: Theme.alpha(Theme.fg, 0.14) }
                }
            }
            Component { id: cApps; Taskbar {} }
            // bandeja, estado, notificaciones y apagado (modo «una sola barra»)
            Component { id: cTray; SystemArea { window: dock; compact: dock.width < 1300; showClock: false } }
            Component { id: cClock; Clock { compact: dock.width < 1300 } }
            Component { id: cWeather; WeatherItem {} }
            Component { id: cSysmon; SysmonItem {} }
            Component { id: cDesktop; DesktopButton {} }

            RowLayout {
                id: row
                anchors.verticalCenter: parent.verticalCenter
                x: !dock.full ? 8 : dock.alignLeft ? 8 : Math.max(8, (card.width - width) / 2)
                Behavior on x { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
                spacing: 2
                Repeater { model: dock.leftIds; Item_ {} }
            }
            // lo que va después de las apps: a la derecha (en forma de dock, justo después)
            RowLayout {
                id: rightRow
                visible: dock.rightIds.length > 0
                anchors.verticalCenter: parent.verticalCenter
                x: dock.full ? card.width - width - 8 : row.x + row.implicitWidth + 10
                spacing: 2
                Repeater { model: dock.rightIds; Item_ {} }
            }
        }

        // ------------------------------------------------ globo al pasar el mouse
        Card {
            id: bubble
            readonly property var g: dock.hoverGroup
            readonly property bool many: g !== null && g.wins.length > 1
            // lista de ventanas al pasar el mouse (Personalizar → Barra). Si se apaga, solo se ve el nombre.
            readonly property bool showList: many && (Settings.dock.previews ?? true)
            visible: g !== null && dock.menuGroup === null && dock.hoverItem !== null
            x: dock.hoverItem ? Math.max(8, Math.min(dock.width - width - 8,
                   dock.hoverItem.mapToItem(dock.contentItem, dock.hoverItem.width / 2, 0).x - width / 2)) : 0
            y: dock.top ? card.y + card.height + 8 : card.y - height - 8
            radius: Theme.radius
            color: Atomic.on ? "transparent" : Theme.alpha(Theme.surfaceHigh, 0.97)
            implicitWidth: bubbleCol.implicitWidth + 20
            implicitHeight: bubbleCol.implicitHeight + 16
            opacity: visible ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.animFast } }

            ColumnLayout {
                id: bubbleCol
                anchors.centerIn: parent
                spacing: 2
                RowLayout {
                    visible: !bubble.showList
                    spacing: 8
                    Txt {
                        text: bubble.g ? (bubble.g.wins.length === 1 && bubble.g.wins[0].title ? bubble.g.wins[0].title : bubble.g.name) : ""
                        font.weight: Font.DemiBold
                        Layout.maximumWidth: 320
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignVCenter
                    }
                    // cierre rápido de la ventana (como la vista previa de Windows)
                    IconButton {
                        visible: (bubble.g?.wins.length ?? 0) === 1
                        icon: "close"; iconSize: 16
                        implicitWidth: 28; implicitHeight: 28
                        tooltip: "Cerrar ventana"
                        onClicked: { bubble.g.wins[0].close(); dock.hoverGroup = null; dock.hoverItem = null; }
                    }
                }
                // varias ventanas: lista para elegir una, como en Windows
                Repeater {
                    model: bubble.showList ? bubble.g.wins : []
                    Rectangle {
                        id: winRow
                        required property var modelData
                        Layout.fillWidth: true
                        implicitWidth: Math.min(340, winTitle.implicitWidth + 60)
                        implicitHeight: 36
                        radius: Theme.radiusSmall
                        color: winArea.containsMouse ? Theme.alpha(Theme.fg, 0.08) : "transparent"
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 8
                            AppIcon { size: 18; name: Wm.winIcon(winRow.modelData) }
                            Txt {
                                id: winTitle
                                Layout.fillWidth: true
                                text: winRow.modelData.title || bubble.g.name
                                elide: Text.ElideRight
                                verticalAlignment: Text.AlignVCenter
                                font.weight: winRow.modelData.activated ? Font.Bold : Font.Normal
                            }
                            Item { implicitWidth: 28; implicitHeight: 28 }
                        }
                        MouseArea {
                            id: winArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: { Wm.show(winRow.modelData); dock.hoverGroup = null; }
                        }
                        IconButton {
                            anchors.right: parent.right
                            anchors.rightMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            icon: "close"; iconSize: 16
                            implicitWidth: 28; implicitHeight: 28
                            tooltip: "Cerrar ventana"
                            onClicked: winRow.modelData.close()
                        }
                    }
                }
            }
            // Sobre el globo la barra no se esconde (con una ventana maximizada se iba antes de llegar a la «×»).
            // El HoverHandler cubre también la «×» de cada fila: el MouseArea de la fila no avisa nada al salir.
            HoverHandler {
                id: bubbleHover
                onHoveredChanged: dock.holdForBubble(hovered)
            }
        }
        // Puente invisible entre la barra y el globo: el mouse cruza los 8 px sin salir de la zona del dock
        Item {
            id: bridge
            visible: bubble.visible
            x: bubble.x
            width: bubble.width
            y: dock.top ? card.y + card.height : bubble.y + bubble.height
            height: dock.top ? bubble.y - y : card.y - y
            HoverHandler {
                id: bridgeHover
                onHoveredChanged: dock.holdForBubble(hovered)
            }
        }
        function holdForBubble(on: bool): void {
            if (on) { hideTimer.stop(); revealTimer.stop(); hovering = true; }
            else { hideTimer.restart(); revealTimer.interval = 700; revealTimer.restart(); }
        }
        Timer {
            id: hideTimer
            interval: 300
            onTriggered: {
                if (bubbleHover.hovered || bridgeHover.hovered) return;
                dock.hoverGroup = null; dock.hoverItem = null;
            }
        }

        // ------------------------------------------------------ menú (clic derecho)
        Card {
            id: menu
            readonly property var g: dock.menuGroup
            visible: g !== null && dock.menuItem !== null
            x: dock.menuItem ? Math.max(8, Math.min(dock.width - width - 8,
                   dock.menuItem.mapToItem(dock.contentItem, dock.menuItem.width / 2, 0).x - width / 2)) : 0
            y: dock.top ? card.y + card.height + 8 : card.y - height - 8
            radius: Theme.radius
            color: Atomic.on ? "transparent" : Theme.alpha(Theme.surfaceHigh, 0.98)
            implicitWidth: 240
            implicitHeight: menuCol.implicitHeight + 12

            ColumnLayout {
                id: menuCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 6
                spacing: 2

                RowLayout {
                    Layout.margins: 8
                    spacing: 10
                    AppIcon { size: 22; name: menu.g ? menu.g.icon : "" }
                    Txt { Layout.fillWidth: true; text: menu.g ? menu.g.name : ""; font.weight: Font.Bold; elide: Text.ElideRight }
                }
                Repeater {
                    model: menu.g ? [
                        { icon: "add", text: "Nueva ventana", show: !!menu.g.entry, run: () => Apps.launch(menu.g.entry) },
                        { icon: menu.g.pinned ? "keep_off" : "keep", text: menu.g.pinned ? "Quitar de la barra" : "Fijar en la barra",
                          show: !!menu.g.entry, run: () => Wm.togglePin(menu.g.id) },
                        { icon: menu.g.wins.every(w => Wm.isMin(w)) ? "open_in_full" : "remove",
                          text: menu.g.wins.every(w => Wm.isMin(w)) ? "Restaurar" : "Minimizar",
                          show: menu.g.wins.length > 0,
                          run: () => menu.g.wins.every(w => Wm.isMin(w)) ? Wm.restore(menu.g.wins[0]) : menu.g.wins.forEach(w => Wm.minimize(w)) },
                        { icon: "close", text: menu.g.wins.length > 1 ? "Cerrar todas las ventanas" : "Cerrar ventana",
                          show: menu.g.wins.length > 0, run: () => menu.g.wins.forEach(w => w.close()) },
                    ].filter(o => o.show) : []
                    Rectangle {
                        id: opt
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: 40
                        radius: Theme.radiusSmall
                        color: optArea.containsMouse ? Theme.alpha(Theme.fg, 0.08) : "transparent"
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            spacing: 12
                            Icon { text: opt.modelData.icon; size: 20; color: Theme.fg }
                            Txt { Layout.fillWidth: true; text: opt.modelData.text }
                        }
                        MouseArea {
                            id: optArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { opt.modelData.run(); dock.closeMenu(); }
                        }
                    }
                }
            }
        }
    }
}
