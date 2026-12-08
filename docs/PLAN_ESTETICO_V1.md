# PLAN ESTÉTICO V1 — RanitaxOS

Plan maestro de pulido visual y personalización para la v1.0. Cada fase es un
bloque autónomo listo para ejecutar en un chat nuevo. Uso:

> **«Ejecuta la Fase X de docs/PLAN_ESTETICO_V1.md»**

Pega el **Bloque 0** siempre (define las reglas). Las fases están ordenadas por
impacto/riesgo: 0 → 1 → 2 → 3 son el mayor salto percibido con menor riesgo
porque se apoyan en infraestructura que ya existe (Modos, undo de Settings,
`update(fields)` de widgets, flag `destacada` de la Store, tokens de Theme).

Stack real (no cambiar): Quickshell + QML (`pkgs/ranitax-interfaz/files/ranitax/`),
compositor Hyprland (tema aplicado por `pkgs/ranitax-interfaz/tema/ranitax-tema`),
estado en `services/Settings.qml` → `~/.config/ranitax/settings.json`,
colores en `~/.local/state/ranitax/colors.json` (los lee `services/Theme.qml`).

---

## ▶️ Bloque 0 — Reglas globales (pegar antes de cada fase)

```text
Eres Arquitecto Senior de Linux (Arch + Hyprland/Wayland), ingeniero de QA y
diseñador UX. Trabajas sobre RanitaxOS v1.0 (Quickshell + QML + Hyprland).
Estado del usuario: services/Settings.qml → ~/.config/ranitax/settings.json.
Tema del sistema: el script pkgs/ranitax-interfaz/tema/ranitax-tema escribe
Hyprland, GTK, Qt/Kvantum y ~/.local/state/ranitax/colors.json (lo lee Theme.qml).

REGLAS INNEGOCIABLES:
1. CAUSA RAÍZ, nunca parches superficiales. Prohibido try/catch vacío, ocultar
   con opacity, o silenciar un síntoma. Explica POR QUÉ falla y corrige el origen.
2. PROACTIVIDAD OBLIGATORIA: al tocar un componente revisa y corrige también los
   adyacentes (quien lo invoca, el servicio que lee, el test que lo cubre). Si ves
   un bug relacionado, arréglalo y decláralo; no esperes a que te lo señale.
3. IDENTIDAD VISUAL INTACTA: paleta, acento #84B98E, íconos, tipografía y "sentir"
   de RanitaxOS no se tocan salvo mejora clara de acabado/fluidez. Usa Theme.* (nada
   de hex suelto), Icon/Material Symbols (nada de emojis como íconos), y respeta
   tests/config/palette-check.py.
4. ESPAÑOL en todo lo visible y en comentarios nuevos.
5. RAM 0 cuando un panel está cerrado: respeta LazyLoader/LazyPanel de shell.qml.
   Detén Timers/FrameAnimation/Process cuando el panel no esté visible.
6. ANTES de decir "listo": ejecuta/valida. Si no puedes verificar algo, di cuál.
7. Cada archivo que entregues: COMPLETO, de la primera a la última línea. Sin
   stubs, sin "...resto igual", sin TODO.

MÉTODO POR TAREA: (a) estado actual real; (b) causa raíz / decisión de diseño en
una frase; (c) cambio; (d) barrido proactivo de adyacentes; (e) correr el checklist.

VERIFICACIÓN BASE (toda fase debe dejarla verde):
[ ] bash tests/config/validate.sh  → sin FALLA (paleta incluida)
[ ] qmllint sobre los .qml tocados → sin errores nuevos (si no existe en CI, añádelo)
[ ] bats de los módulos afectados → verde
[ ] Sin binding loops ni warnings nuevos en la consola de Quickshell
[ ] Abrir/cerrar cada panel tocado no deja Timers/Process vivos (RAM 0 cerrado)
```

---

## 🧱 Fase 0 — Cimientos transversales

Habilita todo lo demás sin cambiar comportamiento visible.

```text
[Pega el Bloque 0]

FASE 0 — Cimientos transversales (base para las fases 1–8; sin cambios de UX visibles).

TAREAS:
1. TOKENS DE ANIMACIÓN unificados en services/Theme.qml:
   - Ya existen animFast/anim/animSlow, animMult y easeOpen (OutBack). Centraliza
     ahí TODAS las duraciones/curvas: añade una curva "spring" reutilizable y
     tokens de duración semánticos. Barre modules/** y components/** reemplazando
     literales dispersos (ej. 160/120/900/380 en OrderChips, Dock, Island) por los
     tokens, de modo que el control "animaciones: suave/normal/rápido" afecte a TODO.
   - No cambies la sensación actual: calibra los tokens para igualar lo de hoy.
2. COMPONENTES REUTILIZABLES nuevos en components/:
   - ContextMenu.qml: menú de clic derecho con glass/acento/anim del sistema.
   - Dialog.qml: diálogo modal de confirmación unificado (reemplaza confirmaciones
     ad-hoc como el "¿Seguro?" de personalize/Home.qml).
   Ambos respetan Theme.*, easeOpen y RAM 0. Reemplaza al menos un uso ad-hoc
   existente por cada uno para validarlos (p. ej. menú de desktop/DesktopIcons.qml).
3. PREVIEW EN VIVO reutilizable para Personalizar:
   - Extrae a un componente el "MiniDesktop/preview" ya usado en páginas con
     preview:true (colors/bar/windows) para poder reusarlo en cualquier página.

CHECKLIST QA (además de la VERIFICACIÓN BASE):
[ ] Con "animaciones" en suave/normal/rápido, TODO el shell cambia de ritmo
    (no quedan animaciones con duración fija ignorando animMult).
[ ] ContextMenu y Dialog se abren/cierran con easeOpen y no dejan foco atrapado.
[ ] Las páginas de Personalizar con preview siguen funcionando igual.
[ ] grep de literales de duración en modules/ (NumberAnimation duration: <n>) se
    reduce drásticamente; los que queden están justificados en un comentario.
```

---

## 🧱 Fase 1 — Personalización que falta

Desbloquea el control de todo lo demás.

```text
[Pega el Bloque 0]

FASE 1 — Opciones de personalización que faltan.

TAREAS:
1. PÁGINA "WIDGETS" CONDICIONAL en personalize/:
   - DesktopWidget.qml ya guarda campos por instancia vía update(fields) en
     Settings.appearance.desktopWidgets (array {id,type,...}). Crea
     personalize/WidgetsPage.qml con una tarjeta por widget activo para editar:
     tamaño (s/m/l), opacidad, estilo de tarjeta (glass/sólido/sin fondo), acento
     propio y formato (ej. reloj 24h, clima °C/°F). Consume esos campos en
     DesktopWidget.qml.
   - En Personalize.qml inserta la página en navModel SOLO si
     Settings.appearance.desktopWidgets.length > 0, y añade sus entradas al índice
     de búsqueda. Grupo "Escritorio".
2. PALETAS DE ACENTO CURADAS en personalize/ColorsPage.qml:
   - Fila de 6–8 swatches con nombre (Jade Ranita=#84B98E por defecto, Charca,
     Ámbar, Coral, Lila…) que hagan Settings.set("appearance","accent",hex). El
     pipeline acento→tema ya funciona (ranitax-tema, matugen o giro de tono).
   - Mejora el toggle de dynamicColors (acento del wallpaper) con vista previa y
     fallback claro si matugen no está.
3. SECCIONES NUEVAS de control (crear páginas o grupos según encaje):
   - Notificaciones: posición, duración, agrupar por app, vista previa de contenido.
   - OSD: posición (abajo/centro/arriba), qué eventos muestran OSD.
   - Barra: densidad (compacta/normal/espaciosa) — añade token en Theme + úsalo en Bar.
   - Dock: estilo de indicador de ventana (punto/raya/ninguno), activar previews.

CHECKLIST QA (además de la VERIFICACIÓN BASE):
[ ] La página Widgets aparece solo con ≥1 widget y desaparece al quitar el último.
[ ] Editar tamaño/opacidad/estilo/acento de un widget se refleja al instante y
    persiste en settings.json (sin cambiar el estilo global a "custom" si no debe).
[ ] Cada swatch de acento aplica a TODO el sistema (shell + ventanas vía ranitax-tema).
[ ] Cada opción nueva tiene su entrada en el buscador de Personalizar.
[ ] Deshacer (undo de Settings) revierte cualquiera de los cambios nuevos.
[ ] bats tests/interfaz/ verde (incl. "piezas nuevas usan Txt/Theme y nada de hex").
```

---

## 🧱 Fase 2 — Paneles principales a nivel flagship

```text
[Pega el Bloque 0]

FASE 2 — Control Center, Dashboard, Launcher y Notificaciones a nivel comercial.

TAREAS:
1. controlcenter/ControlCenter.qml (+ WifiView.qml):
   - Tiles con estados expandibles en línea (Wi-Fi/BT despliegan redes/dispositivos
     como iOS/Plasma, con la curva easeOpen).
   - Sliders de volumen/brillo con relleno de acento; secciones con headers.
   - Más tiles disponibles (modo avión, captura de región, perfil de energía).
2. dashboard/Dashboard.qml:
   - Sparklines animadas de CPU/RAM/disco con el acento; transición de pestañas con
     slide; tarjetas con hover-lift. Umbral de temperatura configurable.
3. launcher/Launcher.qml:
   - Rejilla con íconos grandes y entrada escalonada; resaltado en resultados de
     búsqueda; fila de recientes/sugeridas; transición fluida grid↔búsqueda.
4. notifications/Popups.qml + NotifCard.qml:
   - Apilado con "peek", swipe para descartar, agrupar por app con contador,
     acción/imagen inline, salida fluida. Respeta que emergen de la Island.

CHECKLIST QA (además de la VERIFICACIÓN BASE):
[ ] Expandir Wi-Fi/BT no reabre el panel ni pierde el scroll; cierra bien.
[ ] Las sparklines se detienen cuando el Dashboard está cerrado (RAM 0).
[ ] Buscar en el Launcher resalta coincidencias y Enter abre el primer resultado.
[ ] Varias notificaciones de la misma app se agrupan; swipe descarta solo una.
[ ] Todo usa los tokens de animación de la Fase 0.
```

---

## 🧱 Fase 3 — Island, Dock y Escritorio

```text
[Pega el Bloque 0]

FASE 3 — Island, Dock y Escritorio.

TAREAS:
1. island/Island.qml (aditivo, no rehacer la física de gelatina existente):
   - Scrubber de progreso con tiempo y seek en el estado musicBig (expón
     position/length/seek en services/Media.qml).
   - Estado "quick" al hacer hover en reposo: 2–3 chips (Wi-Fi, no molestar, captura).
   - Opcional: mini-visualizador de audio / línea de letra.
2. bar/Dock.qml (+ Taskbar/DockButton) — ya tiene magnify/bounce/intellihide:
   - Preview en miniatura al hover sobre una app abierta.
   - Indicador de ventana abierta (punto/raya, según la opción de la Fase 1).
   - Rebote de atención cuando una app pide foco (Wm).
3. desktop/DesktopIcons.qml + DesktopWidget.qml:
   - Guía de rejilla al arrastrar (snapping visible) para íconos y widgets.
   - Halo/sombra sutil en widgets; animación de colocación.
   - Usa el ContextMenu.qml de la Fase 0 para el clic derecho.

CHECKLIST QA (además de la VERIFICACIÓN BASE):
[ ] El scrubber refleja la posición real y hacer seek mueve la reproducción.
[ ] El preview del dock aparece/desaparece sin parpadeo y no roba el foco.
[ ] Arrastrar un ícono/widget muestra la guía y suelta alineado; nada se pierde
    ni se duplica en settings.json.
[ ] Las quick actions de la Island no interfieren con los estados música/notif/juego.
```

---

## 🧱 Fase 4 — Retro Store moderna

```text
[Pega el Bloque 0]

FASE 4 — store/StoreWindow.qml a nivel App Store / Bazaar / Discover moderno.

TAREAS:
1. PORTADA "Destacados": banner/carrusel usando el flag `destacada` del catálogo
   TSV, más colecciones curadas ("Esenciales RanitaxOS", "Gaming", "Creatividad").
   Define las colecciones en ribbit tienda (lib/tienda.sh / tienda-curada.tsv).
2. TARJETAS de app con ícono grande, captura (si hay), resumen y botón de estado
   animado (Instalar → Descargando con barra → Abrir). Reusa el pipeline TSV
   --progreso que ya existe.
3. DETALLE con galería de capturas, descripción, metadatos (versión/licencia/tamaño
   ya vienen de pacman/appstream) y "apps relacionadas".
4. Búsqueda prominente + categorías como chips; filtro origen (flatpak/repo) ya existe.
5. ESTADOS vacíos y sin-red ILUSTRADOS (no texto plano); reusa el mensaje
   _TIENDA_SIN_RED del backend.

CHECKLIST QA (además de la VERIFICACIÓN BASE):
[ ] bats tests/ribbit/tienda.bats verde tras cambios en el backend curado.
[ ] Instalar desde una tarjeta: botón pasa Instalar→Descargando(barra)→Abrir, estado
    final correcto, sin Process huérfano al cerrar la ventana.
[ ] Doble clic en Instalar no lanza dos acciones (guard de estado).
[ ] Sin red: portada y detalle muestran el estado ilustrado, no error genérico.
[ ] La Store hereda acento/glass del tema activo.
```

---

## 🧱 Fase 5 — Pantallas de identidad (primera impresión y bloqueo)

```text
[Pega el Bloque 0]

FASE 5 — Welcome, Lock, SDDM, SessionMenu, GameMode, OSDs y Wallpaper.

TAREAS:
1. welcome/Welcome.qml: fondo "charca" vivo, transición de pasos slide+fade,
   previsualización en vivo del escritorio real detrás, cierre con celebración sutil.
2. lock/LockSurface.qml (+ cards/): orbes de acento que laten con el audio, reloj con
   components/RollDigit.qml, entrada escalonada de tarjetas, avatar con anillo de acento.
3. sddm-theme/root/usr/share/sddm/themes/ranitax/Main.qml: IGUALARLO 1:1 al Lock
   (reloj, orbes, avatar, fondo = wallpaper del usuario, misma curva de entrada).
   Comparten colors.json; unifica el lenguaje visual.
4. session/SessionMenu.qml: avatar+saludo, difuminado del fondo real, confirmación de
   apagado opcional con cuenta atrás (usa Dialog.qml de la Fase 0).
5. gamemode/GameModeFx.qml: resumen de qué se activó. osd/Osd.qml: añadir OSD de Caps/
   Num Lock, cambio de modo, micrófono mute y cambio de layout de teclado.
6. wallpapers/WallpaperPicker.qml + modules/Background.qml + components/LiveWallpaper.qml:
   CROSSFADE al cambiar fondo, miniaturas con hover-zoom, favoritos.

CHECKLIST QA (además de la VERIFICACIÓN BASE):
[ ] bats tests/sddm/ y tests/interfaz/test_tema.bats verde; palette-check en SDDM OK.
[ ] Lock y SDDM se ven como la misma pantalla (comparar lado a lado).
[ ] Welcome NO aparece en la sesión en vivo ni en reinstalación (respetar lógica).
[ ] Cambiar wallpaper hace crossfade sin parpadeo y sin recomputar blur por CPU.
[ ] Los OSD nuevos usan el mismo componente/estilo que el de volumen/brillo.
```

---

## 🧱 Fase 6 — Compositor Hyprland

```text
[Pega el Bloque 0]

FASE 6 — Animaciones de ventana y navegación del compositor.

TAREAS:
1. SWITCHER VISUAL Alt+Tab: hoy hl.bind("ALT + Tab", cycle_next()) NO tiene UI. Crea
   modules/switcher/ (QML) con una fila de miniaturas y la activa resaltada (estilo
   macOS/GNOME), alimentada por Wm/Hyprland. Mantén el cambio de foco real.
2. OVERVIEW de workspaces (Super): plugin hyprexpo o vista QML propia con miniaturas
   de cada escritorio. Reusa capturas de Hyprland.
3. CURVAS de cierre/minimizar en ranitax-tema (ya hay abrir zoom/fade/fire/spin y
   squeezimize): curva de cierre que combine con la de apertura y "genie" hacia el
   dock, con bezier unificado al de los tokens del shell (Fase 0).
4. Blur de fondo tras ventanas translúcidas + desaturar ligeramente las inactivas
   (además del dimInactive existente).

CHECKLIST QA (además de la VERIFICACIÓN BASE):
[ ] hyprland --verify-config (o equivalente) valida el Lua generado por ranitax-tema
    en valores límite (gaps=0, dimInactive=0.5, temperaturas extremas).
[ ] Alt+Tab muestra el switcher, resalta la activa y al soltar enfoca la correcta.
[ ] El overview abre/cierra con Super y refleja el nº real de workspaces/ventanas.
[ ] Las opciones nuevas aparecen en personalize/WindowsPage.qml.
[ ] En VM (QT_QUICK_BACKEND=software) no se rompe (efectos reducidos, sin blanco).
```

---

## 🧱 Fase 7 — Coherencia del sistema base (apps externas)

```text
[Pega el Bloque 0]

FASE 7 — Que abrir una app externa NO rompa la estética de RanitaxOS.

TAREAS:
1. Verifica y cierra el pipeline en ranitax-tema: un cambio de acento/modo en vivo
   debe re-tematizar GTK3 (gtk.css), GTK4/libadwaita (gtk-4.0), Qt (Kvantum Ranitax +
   qt6ct), terminal (Kitty ya va), Starship, cursor (bibata, tamaño de mouse.cursorSize)
   e íconos (whitesur/papirus-folders) — todo derivado del mismo colors.json.
2. Flatpaks: overrides de tema (GTK_THEME/icon theme) y acceso a portal para que
   hereden el aspecto. Caso híbrida/NVIDIA ya tratado en la tienda: respétalo.
3. En personalize/ColorsPage.qml: opción "Aplicar el tema a apps GTK/Qt" (on por
   defecto) y "tema oscuro forzado en apps".

CHECKLIST QA (además de la VERIFICACIÓN BASE):
[ ] Cambiar acento/modo y abrir Thunar/Nautilus + una app Qt + un Flatpak: todas
    toman el color/modo nuevo sin reiniciar sesión (o se documenta qué requiere relog).
[ ] tests/config/validate.sh (paleta en css/rasi/kvconfig) verde.
[ ] El tamaño de cursor de Personalizar se aplica a apps nuevas.
```

---

## 🧱 Fase 8 — Firma RanitaxOS (lo que nadie más tiene)

```text
[Pega el Bloque 0]

FASE 8 — Toques originales de identidad (todos desactivables).

TAREAS:
1. "Charca viva": el glow de la Island y los orbes del Lock laten con el nivel de
   audio real (services/Audio.qml + FrameAnimation ya presentes). Sutil.
2. Widget "Ranita viva": mascota de escritorio que parpadea y guiña al hover, usando
   los assets de art/src/ranita/maqueta (GIFs de parpadeo/guiño). Nuevo type en
   desktop/DesktopWidget.qml.
3. "Salto de nenúfar": la ranita del botón de inicio da un salto/ripple de charca al
   abrir el Launcher (bar/Dock.qml + launcher/Launcher.qml).
4. Pack de sonido "Charca" (gotas/burbujas) en services/Sounds.qml + assets .oga,
   mapeado a toggles y notificaciones.
5. "Hora dorada": al atardecer (ligado a display.nightMode=sunset) el acento y el
   fondo viran sutilmente a tonos cálidos (ranitax-tema + services/NightLight.qml).

CHECKLIST QA (además de la VERIFICACIÓN BASE):
[ ] Cada toque de firma tiene su interruptor en Personalizar y OFF lo desactiva del
    todo (sin coste en RAM/CPU cuando está apagado).
[ ] "Charca viva" no sube el uso de CPU en reposo (solo anima con audio activo).
[ ] La mascota respeta el ciclo de vida de los widgets (no rebota al recrearse).
[ ] Los sonidos "Charca" respetan sounds.enabled y sounds.volume.
```

---

## Notas de mantenimiento

- Este archivo es un plan de trabajo temporal para la v1.0; puede borrarse una vez
  completadas las fases o moverse a un seguimiento de issues.
- Antes de cada fase: `git switch` a una rama de trabajo; no tocar `main`.
- Gap de QA recomendado en paralelo: añadir `qmllint` a la verificación del repo
  (no existe hoy) para cazar binding loops y propiedades no resueltas en los .qml.