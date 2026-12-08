# Personalizar: mapeo control → clave → consumidor

Cada control de **Personalizar** escribe una clave en `~/.config/ranitax/settings.json`
(vía `Settings.set` / `Settings.setPath` en `services/Settings.qml`). Esa clave la consume
uno de tres actores:

- **tema** — `pkgs/ranitax-interfaz/tema/ranitax-tema`: regenera colores (matugen) y las
  reglas de Hyprland (`write_hyprland`, bloques `general`, `decoration`, `animations`, `input`).
- **shell** — la propia interfaz Quickshell, en vivo por binding (`services/Theme.qml`,
  `modules/bar/*`, etc.). No pasa por el compositor.
- **servicio** — un singleton dedicado (`services/NightLight.qml`, `services/Brightness.qml`…).

El efecto de un control es inmediato: `Settings.set` escribe y, salvo las claves que no
alteran el tema, dispara `ranitax-tema apply` (ver `applyTheme()` en `Settings.qml`).

## Apariencia y ventanas → **tema**

| Control (Personalizar) | clave | consumidor |
|---|---|---|
| Modo claro/oscuro | `appearance.mode` | tema (`get("dark")`, esquema matugen) |
| Colores dinámicos | `appearance.dynamicColors` | tema (`get("dynamicColors")`) |
| Acento | `appearance.accent` | tema (semilla matugen) |
| Fondo de pantalla | `appearance.wallpaper` | tema + shell (`LiveWallpaper`) |
| Tema de íconos | `appearance.iconTheme` | tema (`get("iconTheme")`) |
| Desenfoque | `appearance.blur` | tema (`get("blur")` → `decoration:blur`) |
| Vidrio (barra/dock/paneles/ventanas) | `appearance.glass.*` | tema (`get("glass")`) + shell |
| Opacidad de ventanas | `appearance.windowOpacity` | tema (`get("windowOpacity")` → `windowrule opacity`) |
| Esquinas / bordes / sombras / gaps / animaciones / títulos / botones … | `windows.*` | tema (`write_hyprland`: `general`, `decoration`, `animations`, hyprbars) |

## Mouse y touchpad → **tema** (bloque `input` de Hyprland)

`mouse.{speed,accel,natural,scrollSpeed,leftHanded,cursorSize,sideButtons}` y
`touchpad.{speed,tapToClick,natural,disableWhileTyping,scrollSpeed,clickMethod}` las escribe
`ranitax-tema` en `input = { … touchpad = { … } }` (y `apply_input_live` las aplica al instante
con `hyprctl keyword`). Verificado en `write_hyprland`.

## Barra, dock, reloj, bloqueo, sonidos → **shell** (en vivo, sin compositor)

| Control | clave | consumidor |
|---|---|---|
| Opacidad de panel / escala de texto / tinte y claridad del vidrio | `appearance.{panelOpacity,textScale,glassTint,glassClarity}` | `services/Theme.qml` |
| Orden / visibilidad de elementos de la barra | `dock.order`, `dock.show*` | `modules/bar/*` (OrderChips, Bar, Dock) |
| Dock: flotante, alineación, tamaño, autohide, intellihide, magnify, posición | `dock.*` | `modules/bar/Dock.qml`, `DockButton.qml` |
| Disposición (una/dos barras), lanzador, barra superior | `layout.*` | `modules/bar/*` |
| Reloj (24 h, fecha, segundos) | `clock.*` | `modules/bar/Clock.qml` |
| Tarjetas y privacidad del bloqueo | `lock.*` | `modules/lock/*` |
| Sonidos (activado, inicio, volumen) | `sounds.*` | `services/Sounds.qml` |
| Widgets del escritorio | `appearance.desktopWidgets`, `appearance.desktopIcons` | `modules/desktop/*` |

## Pantalla → **servicio** (luz nocturna) y **tema** (monitor principal)

| Control | clave | consumidor |
|---|---|---|
| Luz nocturna (activar, modo, horario, temperatura) | `display.{nightLight,nightMode,nightFrom,nightTo,temperature}` | `services/NightLight.qml` |
| Pantalla principal / solo principal | `display.{primary,primaryOnly}` | `services/Shell.qml` |

---

## ⚠️ Hallazgo: controles de imagen de Pantalla **sin efecto** bajo Hyprland

Los cuatro deslizadores de ajuste de imagen de `modules/personalize/DisplayPage.qml`:

| Control | clave que escribe | consumidor real |
|---|---|---|
| Brillo (por software) | `display.brightness` | **ninguno** |
| Contraste | `display.contrast` | **ninguno** |
| Gamma | `display.gamma` | **ninguno** |
| Saturación | `display.saturation` | **ninguno** (tema la carga en `FALLBACK_SETTINGS` pero nunca la aplica) |

**Evidencia:** `grep -rn 'Settings.display.{brightness,contrast,gamma,saturation}'` en toda la
interfaz (fuera de Personalizar) = 0 resultados; `ranitax-tema` no emite ningún `hyprctl`,
gestión de color ni `decoration:screen_shader` con estas claves; el único shader del repo es
`components/Glass.qml` (borde de cristal). El `MultiEffect` de `DisplayPage.qml` (líneas 55-59)
solo tiñe la **miniatura de vista previa**, no la salida real.

**Causa raíz:** son residuo del filtro de color de Wayfire (compositor anterior), nunca
reimplementado en Hyprland. El comentario de cabecera de `DisplayPage.qml` ("se aplican en vivo
con ranitax-tema sobre la salida activa") y el texto de ayuda de Saturación ("el Modo juego lo
apaga") describen comportamiento de Wayfire que ya no existe.

**Remedio recomendado (no aplicado aquí a propósito):** parametrizar un
`decoration:screen_shader` de Hyprland (GLSL con `brightness`, `contrast`, `gamma`, `saturation`)
que `ranitax-tema` regenere al cambiar estas claves, con el Modo juego desactivándolo para no
perder FPS. No se incluye en este cambio porque un `screen_shader` mal formado deja la pantalla
en negro y no es verificable sin un Hyprland con GPU; enviarlo a ciegas sería un parche de riesgo.
Mientras tanto, estos cuatro controles no deben anunciarse como "en vivo".

---

## Auditoría de la bisagra `ranitax-tema` (MÓDULO 4)

Barrido de TODA clave visual de `settings.json` contra lo que `hyprland_lua` emite.
Resultado: **0 claves huérfanas con control de usuario**. Detalle de los casos límite:

### Claves solo-esquema (sin control en Personalizar) corregidas o acotadas

| Clave | Estado anterior | Ahora |
|---|---|---|
| `windows.minimizeAnimation` | declarada en `FALLBACK_SETTINGS` y en el esquema de `Settings.qml` (`zoom\|squeezimize\|none`) pero **ignorada**: el leaf `windowsOut` estaba fijo en `popin 80%` | **cableada** vía `MINIMIZE_STYLE` → leaf `windowsOut` (`none` lo desactiva). Ningún control la escribe aún, pero el valor por defecto del sistema (`zoom`) ya se respeta |
| `windows.wobbly` | declarada (default `false`), **sin consumidor** | **no soportada a propósito**: Hyprland no tiene ventanas «wobbly» nativas (requeriría un plugin que RanitaxOS no empaqueta). Se deja la clave para compatibilidad; no se expone en Personalizar y no debe anunciarse |

### Robustez ante `settings.json` corrupto (valores fuera de rango o de tipo)

Un arnés de 468 combinaciones sobre `hyprland_lua` (texto, `null`, listas, números
enormes/negativos en cada clave numérica) cazó tres fallos que **tumbaban el tema entero**
(excepción → no se escribe el Lua → Hyprland se queda sin reglas):

| Clave | Fallo | Causa raíz | Arreglo |
|---|---|---|---|
| `windows.borderSize` | `int("abc")` → `ValueError`; `int(None)` → `TypeError` | `int()` directo sin el guard `num()` | `int(num(…, 0, 4, 1))` |
| `appearance.windowOpacity` | `float("q")`/`float(None)` → excepción | `float()` directo | `num(…, 0.6, 1.0, 0.9)` |
| `keyboard.options: null` | escribía el literal `kb_options = "None"` en el Lua | `.get("options", "")` devuelve `None` si la clave existe pero es nula → `lua_str(None)` | `.get("options") or ""` |

Regresión cubierta en `tests/interfaz/test_tema.bats` (animación de minimizar, borderSize/
windowOpacity corruptos, `keyboard.options = null`).

### Identidad visual login ↔ bloqueo (verificada)

- **SDDM** (`Main.qml`): paleta Charca fija en el propio QML.
- **hyprlock** (`hyprlock.conf`): `source = ~/.config/hypr/colors.conf` (archivo **estático** del
  skel, no generado por `ranitax-tema`), que define `$rana=84b98e`, `$superficie=24283b`,
  `$texto=c0caf5`, `$texto2=a9b1d6`, `$apagado=565f89`, `$rojo=f7768e` — **idénticos** a los de
  `Main.qml`. Mismas tipografías (Inter), mismo acento verde jade, mismo fondo (`sddm-bg.png`).
- `temperature` (luz nocturna) **sí** tiene consumidor: `services/NightLight.qml` → `hyprsunset -t`
  (no pasa por `ranitax-tema`). No es huérfana.
