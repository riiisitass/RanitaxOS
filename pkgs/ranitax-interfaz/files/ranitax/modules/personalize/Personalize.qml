import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.services
import qs.components

// Personalizar (Super + P): cambia cómo se ve y se comporta el escritorio.
// Una portada con tu estilo y una tarjeta por sección; cada sección es una página corta con lo importante
// primero y lo menos usado en «Más opciones». Los cambios se aplican y guardan al instante; «Deshacer» revierte
// el último cambio (y otra vez, el anterior). Es una ventana normal y solo existe mientras está abierta.
Scope {
    LazyLoader {
        active: Shell.personalizeOpen
        // al cerrar se guarda todo lo pendiente (archivo de ajustes y tema que esperaba su turno)
        onActiveChanged: if (!active) { Settings.flush(); Qt.callLater(gc); }

        FloatingWindow {
            id: win
            Component.onDestruction: Qt.callLater(gc)

            title: "Personalizar"
            // nunca más grande que la pantalla activa (incluido monitor vertical 1080 px)
            readonly property var activeScr: screen ?? Wm.screen
            readonly property int availW: (activeScr?.width ?? 1080) - 64
            readonly property int availH: (activeScr?.height ?? 1080) - 120
            implicitWidth: Math.min(1180, Math.max(640, availW))
            implicitHeight: Math.min(780, Math.max(540, availH))
            minimumSize: Qt.size(Math.min(680, implicitWidth), Math.min(540, implicitHeight))
            maximumSize: Qt.size(Math.max(minimumSize.width, Math.min(1400, availW)), Math.max(minimumSize.height, availH))
            // Al aplicar un fondo o un estilo la ventana entera se oculta ~1,2 s (se manda al escritorio oculto de
            // las minimizadas y vuelve sola): así se ve la animación limpia en el escritorio, sin una superficie negra.
            // cristal: la ventana deja pasar el fondo (Hyprland lo desenfoca) y solo el contenido es casi sólido
            color: Atomic.on ? Theme.alpha(Theme.surface, 0.55) : Theme.surface
            Connections {
                target: Shell
                function onWallpaperPeekChanged(): void {
                    const w = Wm.shellWindow(win.title);
                    if (!w) return;
                    if (Shell.wallpaperPeek) Wm.minimize(w);
                    else Wm.restore(w);
                }
            }
            visible: true
            onVisibleChanged: if (!visible) Shell.personalizeOpen = false

            readonly property var pages: [
                { id: "profile", t: "Perfil", i: "person", h: "¿Para qué usas tu PC? Trabajo y estudio, Gaming o Completo.", c: profilePage },
                { id: "styles", t: "Estilos", i: "auto_awesome", h: "Cambia todo el escritorio con un clic.", c: stylesPage },
                { id: "colors", t: "Fondo y colores", i: "wallpaper", h: "Fondo de pantalla, modo claro u oscuro, acento, íconos y efecto vidrio.", c: colorsPage, preview: true },
                { id: "bar", t: "Barra de tareas", i: "dock_to_bottom", h: "Dónde va, cómo se ve y qué aparece en ella.", c: taskbarPage, preview: true },
                { id: "launcher", t: "Menú Inicio", i: "apps", h: "Cómo sale el menú de apps y qué apps muestra.", c: launcherPage },
                { id: "desktop", t: "Escritorio", i: "desktop_windows", h: "Íconos de archivos y apps sobre el fondo, como en Windows.", c: desktopPage },
                { id: "widgets", t: "Widgets", i: "widgets", h: "Ajusta cada widget del escritorio: tamaño, opacidad, estilo de tarjeta, acento y formato.", c: widgetsPage },
                { id: "windows", t: "Ventanas", i: "web_asset", h: "Esquinas, botones y animaciones de las ventanas.", c: windowsPage, preview: true },
                { id: "lock", t: "Pantalla de bloqueo", i: "lock", h: "Tu foto, tu contraseña y qué tarjetas se ven.", c: lockPage },
                { id: "notifications", t: "Notificaciones", i: "notifications", h: "Dónde aparecen, cuánto duran, si se agrupan y qué muestran.", c: notificationsPage },
                { id: "osd", t: "Indicador en pantalla", i: "tune", h: "La píldora de volumen y brillo: dónde aparece y para qué eventos.", c: osdPage },
                { id: "modes", t: "Modos", i: "self_improvement", h: "Relajación, Concentración, Noche o los tuyos: cambian varias cosas a la vez.", c: modesPage },
                { id: "sounds", t: "Sonidos", i: "music_note", h: "Los sonidos del sistema y su volumen.", c: soundsPage },
                { id: "display", t: "Pantalla", i: "brightness_6", h: "Monitores, luz nocturna, brillo, contraste, gamma y saturación.", c: displayPage },
                { id: "input", t: "Teclado y mouse", i: "keyboard", h: "Distribución del teclado, velocidad del mouse, desplazamiento y clics.", c: inputPage },
                { id: "migrate", t: "Pasar desde Windows", i: "move_to_inbox", h: "Trae tus documentos, fotos, música y favoritos desde la partición de Windows.", c: migratePage },
                { id: "games", t: "Juegos", i: "stadia_controller", h: "Modo consola: tus juegos a pantalla completa, manejables con mando.", c: gamesPage },
                { id: "assistant", t: "Asistente", i: "neurology", h: "Chat con IA que funciona sin internet, en tu equipo.", c: assistantPage },
                { id: "health", t: "Salud del sistema", i: "health_and_safety", h: "Diagnóstico con ribbit e instantáneas de recuperación.", c: healthPage },
            ]
            // Menú lateral: tres grupos con nombres cortos (n) en vez de once entradas sueltas
            readonly property var navGroups: [
                { t: "Apariencia", ids: ["profile", "styles", "colors", "windows", "lock"] },
                { t: "Escritorio", ids: ["bar", "launcher", "desktop", "notifications", "osd", "modes", "sounds"] },
                { t: "Sistema", ids: ["display", "input", "games", "assistant", "migrate", "health"] },
            ]
            readonly property var navShort: ({ colors: "Fondo y colores", bar: "Barra de tareas", lock: "Bloqueo", input: "Teclado y mouse", health: "Salud", migrate: "Desde Windows" })
            readonly property var navModel: {
                const out = [{ id: "home", t: "Resumen", i: "home" }];
                for (const g of navGroups) {
                    out.push({ header: g.t });
                    for (const id of g.ids) {
                        const p = pages.find(x => x.id === id);
                        if (p) out.push(p);
                        // «Widgets» aparece justo tras «Escritorio», solo si hay al menos un widget activo
                        if (id === "desktop" && (Settings.appearance.desktopWidgets?.length ?? 0) > 0) {
                            const wp = pages.find(x => x.id === "widgets");
                            if (wp) out.push(wp);
                        }
                    }
                }
                return out;
            }
            // nombres viejos de páginas (IPC y ajustes guardados)
            readonly property var aliases: ({ "bar-old": "bar" })
            property string current: "home"
            readonly property var page: pages.find(p => p.id === current) ?? null
            function go(id: string): void {
                id = aliases[id] ?? id;
                current = pages.some(p => p.id === id) ? id : "home";
                Settings.setUi("advanced", false);
                search.text = "";
            }

            // buscador: qué opción está en qué sección
            readonly property var index: [
                ["transparente transparencia barra", "bar", "Transparencia de la barra"], ["arriba abajo posición barra", "bar", "Barra arriba o abajo"],
                ["flotante pegada dock forma barra", "bar", "Forma de la barra"], ["reloj hora fecha segundos 24", "bar", "Reloj"],
                ["clima tiempo temperatura", "bar", "Clima en la barra"], ["uso pc cpu ram memoria procesador", "bar", "Uso del PC en la barra"],
                ["mostrar escritorio minimizar todo", "bar", "Botón «Mostrar escritorio»"], ["ocultar automáticamente esconder", "bar", "Ocultar la barra"],
                ["inicio buscar botones elementos orden", "bar", "Qué aparece en la barra"], ["isla dinámica", "bar", "Isla dinámica"],
                ["fondo pantalla wallpaper imagen video", "colors", "Fondo de pantalla"], ["oscuro claro modo", "colors", "Modo claro u oscuro"],
                ["acento color", "colors", "Color de acento"], ["íconos iconos tema carpetas", "colors", "Tema de íconos"],
                ["vidrio desenfoque blur opacidad cristal tinte", "colors", "Efecto vidrio"], ["texto tamaño letra fuente", "colors", "Tamaño del texto"],
                ["apps aplicaciones gtk qt flatpak tema colores externas firefox libreoffice kde gnome forzar oscuro", "colors", "Apariencia de las apps"],
                ["firma ranitax salto nenúfar nenufar onda ripple charca hora dorada atardecer cálido tinte identidad", "colors", "Firma RanitaxOS"],
                ["ranita viva mascota widget rana salto parpadea escritorio", "desktop", "Ranita viva"],
                ["escritorio íconos iconos papelera anclar", "desktop", "Íconos en el escritorio"],
                ["esquinas redondas ventanas", "windows", "Esquinas de las ventanas"], ["botones cerrar minimizar izquierda", "windows", "Botones de las ventanas"],
                ["animaciones abrir escritorio cambiar", "windows", "Animaciones"], ["sombra sombras borde separación espacio gaps oscurecer atenuar decoración", "windows", "Decoración de ventanas"], ["mosaico tiling organizar", "windows", "Mosaico automático"],
                ["bloqueo tarjetas privacidad clima ciudad foto perfil avatar cuenta contraseña", "lock", "Pantalla de bloqueo"], ["sonidos volumen inicio", "sounds", "Sonidos"],
                ["monitor monitores pantalla principal luz nocturna brillo contraste gamma saturación temperatura aviso rendimiento", "display", "Monitores y pantalla"],
                ["teclado distribución latinoamericano españa arroba eñe mouse ratón touchpad velocidad rueda zurdo puntero cursor", "input", "Teclado, mouse y touchpad"],
                ["salud sistema doctor ribbit snapper snapshots instantáneas rollback restaurar secure boot", "health", "Salud del sistema y Snapper"],
                ["estilo estilos shell serpantium atomic caelestial compartir exportar", "styles", "Estilos y forma del shell"],
                ["perfil perfiles trabajo estudio gaming completo", "profile", "Perfil de uso"],
                ["menu menú inicio esquina pantalla completa apps ocultas", "launcher", "Menú Inicio"],
                ["modo modos relajación concentración noche", "modes", "Modos rápidos"],
                ["juegos consola mando gamepad control steam lutris heroic mangohud gamescope fps", "games", "Modo consola"],
                ["asistente ia inteligencia artificial chat ollama modelo local privacidad sin internet", "assistant", "Asistente con IA local"],
                ["windows migrar pasar archivos favoritos ntfs", "migrate", "Pasar desde Windows"],
                ["widgets widget reloj clima notas bateria agregar quitar", "desktop", "Widgets del escritorio"],
                ["widgets widget tamaño opacidad acento formato unidad celsius fahrenheit ajustar", "widgets", "Ajustes de cada widget"],
                ["notificaciones avisos emergentes posición duración agrupar privacidad contenido no molestar dnd", "notifications", "Notificaciones"],
                ["osd indicador volumen brillo píldora pantalla posición", "osd", "Indicador en pantalla (OSD)"],
                ["densidad barra compacta espaciosa relleno aire", "bar", "Densidad de la barra"],
                ["indicador ventana abierta punto raya dock foco", "bar", "Indicador de ventana del dock"],
                ["vista previa ventanas dock pasar mouse lista", "bar", "Lista de ventanas del dock"]
            ]
            readonly property var results: {
                const q = search.text.trim().toLowerCase();
                if (q.length < 2) return [];
                const words = q.split(/\s+/);
                return index.filter(e => words.every(w => (e[0] + " " + e[2].toLowerCase()).includes(w))).slice(0, 6);
            }

            Component.onCompleted: {
                Settings.snapshot();
                Settings.setUi("advanced", false);
                if (Settings.ui.page) { win.go(Settings.ui.page); Settings.setUi("page", ""); }
            }
            Connections {
                target: Settings.ui
                function onPageChanged() {
                    if (Settings.ui.page) { win.go(Settings.ui.page); Settings.setUi("page", ""); }
                }
            }

            Component { id: homePage; Home { onGo: id => win.go(id) } }
            Component { id: stylesPage; StylesPage {} }
            Component { id: colorsPage; ColorsPage {} }
            Component { id: taskbarPage; TaskbarPage {} }
            Component { id: desktopPage; DesktopPage {} }
            Component { id: widgetsPage; WidgetsPage {} }
            Component { id: windowsPage; WindowsPage {} }
            Component { id: lockPage; LockPage {} }
            Component { id: notificationsPage; NotificationsPage {} }
            Component { id: osdPage; OsdPage {} }
            Component { id: soundsPage; SoundsPage {} }
            Component { id: displayPage; DisplayPage {} }
            Component { id: inputPage; InputPage {} }
            Component { id: healthPage; HealthPage {} }
            Component { id: profilePage; ProfilePage {} }
            Component { id: modesPage; ModesPage {} }
            Component { id: gamesPage; GamesPage {} }
            Component { id: assistantPage; AssistantPage {} }
            Component { id: launcherPage; LauncherPage {} }
            Component { id: migratePage; MigratePage {} }

            Shortcut { sequence: "Escape"; onActivated: { if (win.current === "home") Shell.personalizeOpen = false; else win.go("home"); } }
            Shortcut { sequence: "Alt+Left"; onActivated: win.go("home") }
            Shortcut { sequence: "Ctrl+F"; onActivated: { if (win.page) win.go("home"); search.forceActiveFocus(); } }
            Shortcut { sequence: "Ctrl+Z"; onActivated: if (Settings.changed) Settings.undo() }

            // Para probar sin mouse: qs ipc call personalize page bar
            IpcHandler {
                target: "personalize"
                function page(id: string): void { win.go(id); }
                function advanced(on: bool): void { Settings.setUi("advanced", on); }
                function scroll(y: real): void { flick.contentY = y; }
                function find(text: string): void { win.go("home"); search.text = text; }
            }

            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                // ---------------------------------------------------- encabezado
                RowLayout {
                    id: header
                    z: 10
                    Layout.fillWidth: true
                    Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.topMargin: 20; Layout.bottomMargin: 12
                    spacing: 12

                    // Arrastrar el encabezado mueve la ventana (no tiene barra de título de Hyprland): primero se pide
                    // al compositor un movimiento nativo (xdg_toplevel.move); si no lo acepta, se mueve con hyprctl.
                    DragHandler {
                        id: moveDrag
                        target: null
                        property bool system: false
                        onActiveChanged: {
                            if (!active) { moveTick.stop(); return; }
                            const w = header.Window.window;
                            system = false;
                            try { system = !!(w && w.startSystemMove && w.startSystemMove()); } catch (e) { system = false; }
                            if (!system) moveTick.start();
                        }
                    }
                    // Respaldo: cada 50 ms mueve la ventana lo que el puntero se alejó del punto donde se tomó
                    Timer {
                        id: moveTick
                        interval: 50
                        repeat: true
                        onTriggered: {
                            const dx = Math.round(moveDrag.translation.x), dy = Math.round(moveDrag.translation.y);
                            const h = Wm.hyprOf(Wm.shellWindow(win.title));
                            if (!h || (Math.abs(dx) < 2 && Math.abs(dy) < 2)) return;
                            Hyprland.dispatch(`hl.dsp.window.move({ x = ${dx}, y = ${dy}, relative = true, window = 'address:${Wm._addr(h)}' })`);
                        }
                    }

                    // cerrar / minimizar / maximizar (a la izquierda o a la derecha, según Personalizar → Ventanas)
                    WindowControls {
                        visible: Settings.windows.buttonsLeft
                        Layout.rightMargin: 8
                        title: win.title
                        onClose: Shell.personalizeOpen = false
                    }

                    // atrás (en una sección) o el ícono de Personalizar (en la portada)
                    Rectangle {
                        implicitWidth: 46; implicitHeight: 46; radius: 14
                        color: win.page ? (backArea.containsMouse ? Theme.surfaceHighest : Theme.surfaceHigh) : "transparent"
                        Image {
                            visible: !win.page
                            anchors.fill: parent
                            source: Quickshell.shellDir + "/assets/ranitax-personalize.svg"
                            sourceSize: Qt.size(92, 92)
                        }
                        Icon { visible: !!win.page; anchors.centerIn: parent; text: "arrow_back"; size: 22; color: Theme.fg }
                        MouseArea { id: backArea; anchors.fill: parent; enabled: !!win.page; hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor; onClicked: win.go("home") }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Txt { visible: !!win.page; Layout.fillWidth: true; text: "Personalizar"; color: Theme.fgMuted; font.pixelSize: Theme.textSmall }
                        Txt { Layout.fillWidth: true; text: win.page ? win.page.t : "Personalizar"; font.pixelSize: Theme.textTitle + 6; font.weight: Font.Black }
                        Txt { Layout.fillWidth: true; text: win.page ? win.page.h : "Elige qué quieres cambiar"; color: Theme.fgMuted }
                    }

                    // buscador (en la portada)
                    Rectangle {
                        id: searchBox
                        visible: !win.page
                        implicitWidth: 340; implicitHeight: 46; radius: 15
                        color: Theme.surfaceContainer
                        border.width: search.activeFocus ? 2 : 1
                        border.color: search.activeFocus ? Theme.alpha(Theme.primary, 0.7) : Theme.alpha(Theme.fg, 0.08)
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14
                            spacing: 10
                            Icon { text: "search"; size: 20; color: Theme.fgMuted }
                            TextInput {
                                id: search
                                Layout.fillWidth: true
                                color: Theme.fg; font.family: Theme.font; font.pixelSize: Theme.textNormal
                                selectionColor: Theme.alpha(Theme.primary, 0.4)
                                clip: true
                                onAccepted: if (win.results.length) win.go(win.results[0][1])
                                Txt { visible: !search.text; width: parent.width; anchors.verticalCenter: parent.verticalCenter
                                      text: "Buscar: «transparente», «reloj», «fondo»…"; color: Theme.fgMuted }
                            }
                        }
                    }
                    PillButton {
                        text: "Deshacer"; icon: "undo"
                        tooltip: "Deshacer último cambio"
                        enabled_: Settings.changed
                        onClicked: Settings.undo()
                    }
                    WindowControls {
                        visible: !Settings.windows.buttonsLeft
                        Layout.leftMargin: 8
                        title: win.title
                        onClose: Shell.personalizeOpen = false
                    }
                }

                // ---------------------------------------------------- cuerpo (barra lateral + contenido)
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0

                    // Barra lateral persistente de categorías (visible en ventanas >= 840px)
                    Rectangle {
                        visible: win.width >= 840
                        Layout.preferredWidth: 216
                        Layout.fillHeight: true
                        color: Atomic.on ? Theme.alpha(Theme.veil, Theme.dark ? 0.03 : 0.02) : Theme.surfaceLow
                        Rectangle {
                            anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom
                            width: 1; color: Atomic.on ? Theme.glassRim : Theme.alpha(Theme.fg, 0.06)
                        }
                        Flickable {
                            anchors.fill: parent
                            anchors.margins: 12
                            contentHeight: navCol.implicitHeight
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            ColumnLayout {
                                id: navCol
                                width: parent.width
                                spacing: 4

                                Repeater {
                                    model: win.navModel
                                    Rectangle {
                                        id: navItem
                                        required property var modelData
                                        readonly property bool header: !!modelData.header
                                        readonly property bool active: !header && win.current === modelData.id
                                        Layout.fillWidth: true
                                        Layout.topMargin: header ? 8 : 0
                                        implicitHeight: header ? 24 : 38
                                        radius: Theme.radiusSmall
                                        color: active ? Theme.alpha(Theme.primary, 0.16) : (navMa.containsMouse ? Theme.surfaceHigh : "transparent")
                                        border.width: active ? 1 : 0
                                        border.color: Theme.alpha(Theme.primary, 0.35)
                                        Behavior on color { ColorAnimation { duration: Theme.animFast } }

                                        Txt {
                                            visible: navItem.header
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
                                            text: navItem.modelData.header ?? ""
                                            font.pixelSize: Theme.textSmall
                                            font.weight: Font.Bold
                                            font.letterSpacing: 0.6
                                            color: Theme.fgMuted
                                            elide: Text.ElideRight
                                            verticalAlignment: Text.AlignVCenter
                                        }
                                        RowLayout {
                                            visible: !navItem.header
                                            anchors.fill: parent
                                            anchors.leftMargin: 12; anchors.rightMargin: 12
                                            spacing: 10
                                            Icon {
                                                text: navItem.modelData.i ?? ""
                                                size: 18
                                                fill: navItem.active ? 1 : 0
                                                color: navItem.active ? Theme.primary : Theme.fgMuted
                                            }
                                            Txt {
                                                Layout.fillWidth: true
                                                text: win.navShort[navItem.modelData.id] ?? navItem.modelData.t ?? ""
                                                font.weight: navItem.active ? Font.Bold : Font.Medium
                                                elide: Text.ElideRight
                                                verticalAlignment: Text.AlignVCenter
                                                color: navItem.active ? Theme.fg : Theme.fgMuted
                                            }
                                        }
                                        MouseArea {
                                            id: navMa
                                            anchors.fill: parent
                                            enabled: !navItem.header
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: win.go(navItem.modelData.id)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Flickable {
                        id: flick
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentHeight: body.implicitHeight + 40
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        // panel de contenido más sólido en cristal (los textos largos se leen sin pelear con el fondo)
                        Rectangle {
                            parent: flick
                            anchors.fill: parent
                            z: -1
                            visible: Atomic.on
                            color: Theme.alpha(Theme.surface, 0.9)
                        }

                        ColumnLayout {
                            id: body
                            x: 24
                            width: flick.width - 48
                            spacing: 16

                            // vista previa en vivo, arriba de las secciones visuales
                            MiniDesktop {
                                visible: !!win.page && !!win.page.preview
                                Layout.fillWidth: true
                                Layout.preferredHeight: visible ? 170 : 0
                                v: Settings.visualState()
                            }
                            Loader {
                                id: loader
                                Layout.fillWidth: true
                                active: win.visible
                                sourceComponent: win.page ? win.page.c : homePage
                                // entrada suave al cambiar de sección
                                opacity: 0
                                onLoaded: { flick.contentY = 0; fade.restart(); }
                                NumberAnimation on opacity { id: fade; from: 0; to: 1; duration: Theme.anim; easing.type: Easing.OutCubic }
                                transform: Translate { y: (1 - loader.opacity) * 14 }
                            }
                        }

                        // barra de desplazamiento fina
                        Rectangle {
                            visible: flick.contentHeight > flick.height
                            x: flick.width - 8
                            y: flick.contentY + flick.visibleArea.yPosition * flick.height
                            width: 4
                            height: flick.visibleArea.heightRatio * flick.height
                            radius: 2
                            color: Theme.alpha(Theme.fg, 0.25)
                        }
                    }
                }
            }


            // resultados del buscador (debajo de la caja)
            Rectangle {
                visible: !win.page && win.results.length > 0
                // se recalcula al cambiar los resultados o el tamaño (mapToItem no avisa solo)
                x: { win.results; win.width; return searchBox.mapToItem(win.contentItem, 0, 0).x; }
                y: { win.results; win.width; return searchBox.mapToItem(win.contentItem, 0, 0).y + searchBox.height + 6; }
                width: searchBox.width
                height: resCol.implicitHeight + 12
                radius: 14
                color: Theme.surfaceHigh
                border.width: 1; border.color: Theme.alpha(Theme.fg, 0.1)
                z: 50
                Column {
                    id: resCol
                    x: 6; y: 6; width: parent.width - 12
                    Repeater {
                        model: win.results
                        Rectangle {
                            id: res
                            required property var modelData
                            width: resCol.width; height: 44; radius: 10
                            color: resArea.containsMouse ? Theme.surfaceHighest : "transparent"
                            Column {
                                anchors.verticalCenter: parent.verticalCenter; x: 12; width: parent.width - 24; spacing: 2
                                Txt { width: parent.width; text: res.modelData[2]; font.weight: Font.DemiBold }
                                Txt { width: parent.width; text: (win.pages.find(p => p.id === res.modelData[1])?.t ?? ""); color: Theme.fgMuted; font.pixelSize: Theme.textSmall }
                            }
                            MouseArea { id: resArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: win.go(res.modelData[1]) }
                        }
                    }
                }
            }
        }
    }
}
