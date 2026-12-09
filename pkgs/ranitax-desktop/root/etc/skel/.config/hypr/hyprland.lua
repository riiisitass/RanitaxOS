-- RanitaxOS: Hyprland (Hyprland >= 0.55 se configura en Lua)
-- Este archivo es tuyo: ribbit update no lo toca. Para volver al de RanitaxOS: ribbit theme reset

-- Paleta rana (frogcam, base Tokyo Night). hyprlock usa la misma en colors.conf.
local c = {
    fondo = "rgb(1a1b26)", superficie = "rgb(24283b)", borde = "rgb(2f344d)",
    rana = "rgb(84b98e)", azul = "rgb(7aa2f7)",
}

local mod      = "SUPER"
local terminal = "kitty"
local files    = "thunar"

-- Escala: la automática pone 1.5 en un portátil 1080p de 15" (quedan 1280×720 útiles y todo se ve gigante). Por eso
-- va a 1 hasta 1440p; 1.25 sobre 1440p y 1.5 desde 4K. En VirtualBox (lo avisa ranitax-hypr-launch) siempre 1.
local function escala(m)
    if os.getenv("RANITAX_VIRTUALBOX") == "1" or not m or not m.height then return 1 end
    if m.height >= 2160 then return 1.5 end
    if m.height > 1440 then return 1.25 end
    return 1
end
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })
-- Monitores que se recuerdan: lo que elegiste (resolución, posición, escala) lo guarda ranitax-monitores y manda
-- sobre la escala automática. Para volver a lo automático: ranitax-monitores olvidar
local okm, guardados = pcall(dofile, (os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")) .. "/ranitax/monitores.lua")
if not okm or type(guardados) ~= "table" then guardados = {} end
for _, g in pairs(guardados) do pcall(hl.monitor, g) end
local function escalar(m)
    local e = escala(m)
    if m and m.name and guardados[m.name] then return end
    if m and m.name and e ~= 1 and m.scale ~= e then
        pcall(hl.monitor, { output = m.name, mode = "preferred", position = "auto", scale = e })
    end
end
hl.on("monitor.added", escalar)
for _, m in ipairs(hl.get_monitors and hl.get_monitors() or {}) do escalar(m) end

---- Arranque de la sesión ----
hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP HYPRLAND_INSTANCE_SIGNATURE XDG_DATA_DIRS && systemctl --user start pipewire.socket pipewire-pulse.socket wireplumber.service")
    hl.exec_cmd("systemctl --user start hyprpolkitagent")
    -- Programas de /etc/xdg/autostart (applet de red, ribbit steam dgpu…)
    hl.exec_cmd("systemctl --user start xdg-desktop-autostart.target")
    -- En el USB en vivo no hay bloqueo ni hypridle: liveuser no tiene contraseña y quedaría encerrado.
    hl.exec_cmd("[ -d /run/archiso ] || [ \"$USER\" = liveuser ] || exec hypridle")
    -- Interfaz (Quickshell): barra, dock, fondo, paneles, notificaciones,
    -- indicador de volumen y brillo, y bienvenida del primer inicio. Si falla, pasa a Waybar.
    hl.exec_cmd("ranitax-shell")
    -- Monitor principal elegido en Personalizar → Pantalla (display.primary).
    hl.exec_cmd("ranitax-monitor-principal")
    -- Historial del portapapeles (Super+V).
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
    -- Colores, íconos, tema de GTK/Qt y fuentes los pone ranitax-tema según el estilo elegido (Personalizar).
end)

hl.env("XCURSOR_THEME", "Bibata-Modern-Classic")
hl.env("XCURSOR_SIZE", "24")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("MOZ_ENABLE_WAYLAND", "1")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
-- En VirtualBox (lo detecta ranitax-hypr-launch) las apps dibujan por software: su 3D tumba kitty, Steam y la VM.
if os.getenv("RANITAX_APPS_GL_SOFTWARE") == "1" then hl.env("LIBGL_ALWAYS_SOFTWARE", "1") end

hl.config({
    input = {
        kb_layout = "latam",
        follow_mouse = 1,
        touchpad = { natural_scroll = true, tap_to_click = true },
    },
    general = {
        gaps_in = 5,
        gaps_out = 10,
        border_size = 2,
        col = {
            active_border = { colors = { c.rana, c.azul }, angle = 45 },
            inactive_border = c.borde,
        },
        layout = "dwindle",
        -- Agrandar y achicar ventanas flotantes tomándolas desde sus bordes (con un margen extra de 12 px)
        resize_on_border = true,
        extend_border_grab_area = 12,
    },
    decoration = {
        rounding = 10,
        -- Las ventanas son opacas: el desenfoque solo se nota en la barra y el lanzador (layer_rule).
        blur = { enabled = true, size = 6, passes = 2 },
        shadow = { enabled = true, range = 12, color = c.fondo },
    },
    animations = { enabled = true },
    dwindle = { preserve_split = true },
    -- Restaurar una ventana desde el dock no lleva el mouse al centro de la ventana.
    cursor = { no_warps = true },
    misc = {
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        force_default_wallpaper = 0,
    },
})

-- Animaciones cortas: la velocidad va en décimas de segundo (1.5 a 2.5 = 150 a 250 ms).
hl.curve("rana", { type = "bezier", points = { {0.05, 0.9}, {0.1, 1.05} } })
hl.animation({ leaf = "windows",    enabled = true, speed = 2,   bezier = "rana", style = "slide" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.5, bezier = "default", style = "popin 80%" })
hl.animation({ leaf = "border",     enabled = true, speed = 2.5, bezier = "default" })
hl.animation({ leaf = "fade",       enabled = true, speed = 2,   bezier = "default" })
hl.animation({ leaf = "fadeSwitch", enabled = false })
hl.animation({ leaf = "workspaces", enabled = true, speed = 2,   bezier = "rana", style = "slide" })
-- Minimizar y restaurar desde el dock (escritorio especial «minimizadas»): entra con fundido en vez de aparecer de golpe.
hl.curve("suave", { type = "bezier", points = { {0.25, 0.1}, {0.25, 1} } })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 2.5, bezier = "suave", style = "fade" })
hl.animation({ leaf = "windowsMove",      enabled = true, speed = 2.5, bezier = "suave" })

-- Estilo elegido en Personalizar (bordes, esquinas, desenfoque de la interfaz, animaciones, mouse y touchpad):
-- lo escribe ranitax-tema y se carga aquí, así lo que pongas más abajo en este archivo manda.
pcall(dofile, (os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")) .. "/ranitax/hyprland-tema.lua")

-- Interfaz clásica de respaldo (si la principal falla): desenfoque de Waybar y Rofi.
hl.layer_rule({ name = "blur-waybar", match = { namespace = "^waybar$" }, blur = true })
hl.layer_rule({ name = "blur-rofi",   match = { namespace = "^rofi$" },   blur = true })

-- Tres dedos en el touchpad: cambiar de escritorio (como GNOME y macOS).
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

---- Ventanas ----
-- Ventanas de ajustes y diálogos: flotantes y centradas, con un tamaño cómodo.
for _, r in ipairs({
    { "ajustes-sonido",     "^(org.pulseaudio.pavucontrol|pavucontrol)$", "900 600" },
    { "ajustes-bluetooth",  "^(blueman-manager|.blueman-manager-wrapped)$", "800 560" },
    { "ajustes-red",        "^(nm-connection-editor)$",                  "800 560" },
    { "ajustes-pantallas",  "^(nwg-displays)$",                          "1000 650" },
    { "calculadora",        "^(org.gnome.Calculator)$",                  "420 620" },
    { "comprimidos",        "^(org.gnome.FileRoller|file-roller)$",      "900 600" },
    { "capturas",           "^(com.gabm.satty)$",                        "1100 750" },
}) do
    hl.window_rule({ name = r[1], match = { class = r[2] }, float = true, center = true, size = r[3] })
end
-- Terminal y Archivos: tamaño cómodo en vez del mínimo de la app (el tamaño solo cuenta cuando flotan).
hl.window_rule({ name = "terminal-tamano", match = { class = "^(kitty)$" }, size = "900 560", center = true })
hl.window_rule({ name = "archivos-tamano", match = { class = "^(thunar)$" }, size = "1100 700", center = true })
-- Personalizar, Ranitax Store y el instalador: centrados dentro del área útil (nunca bajo la barra ni el dock).
hl.window_rule({ name = "ventanas-ranitax", match = { class = "^(org.quickshell)$", title = "^(Personalizar|Ranitax Store)$" }, float = true, center = true })
hl.window_rule({ name = "instalador", match = { class = "^(calamares|io.calamares.calamares)$" }, float = true, center = true, size = "1100 720" })
-- Ventanas de "copiando archivos…" de Thunar y diálogos de abrir/guardar.
hl.window_rule({ name = "thunar-progreso", match = { class = "^(thunar)$", title = "^(Progreso de la operación|File Operation Progress)$" }, float = true, center = true })
hl.window_rule({ name = "dialogos-archivo", match = { title = "^(Abrir archivo|Guardar como|Open File|Save As)(.*)$" }, float = true, center = true })
-- Imagen dentro de imagen del navegador: flotante, fija en todos los escritorios.
hl.window_rule({ name = "pip", match = { title = "^(Picture-in-Picture|Imagen en imagen)$" }, float = true, pin = true })

---- Atajos ----
-- Atajos de la interfaz (`qs -c ranitax ipc`). Los scripts ranitax-* hacen lo mismo y, con la
-- interfaz clásica de respaldo, abren Rofi.
local function shell(fn) return hl.dsp.exec_cmd("qs -c ranitax ipc call shell " .. fn) end
-- Super solo (al soltarlo): menú de apps
hl.bind(mod .. " + SUPER_L", shell("launcher"), { release = true })
-- Ctrl + Esc: abre y cierra el menú de apps (como en Windows)
hl.bind("CTRL + Escape", shell("launcher"))
hl.bind(mod .. " + Return", hl.dsp.exec_cmd(terminal))
hl.bind(mod .. " + E", hl.dsp.exec_cmd(files))
hl.bind(mod .. " + B", hl.dsp.exec_cmd("ranitax-librewolf"))
hl.bind(mod .. " + L", hl.dsp.exec_cmd("loginctl lock-session"))
hl.bind(mod .. " + Q", hl.dsp.window.close())
hl.bind("ALT + F4", hl.dsp.window.close())
hl.bind(mod .. " + D", shell("toggleDesktop"))
hl.bind(mod .. " + H", shell("minimize"))
hl.bind(mod .. " + F", hl.dsp.window.fullscreen())
hl.bind(mod .. " + T", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mod .. " + V", shell("clipboard"))
hl.bind(mod .. " + A", shell("controlCenter"))
hl.bind(mod .. " + N", shell("controlCenter"))
hl.bind(mod .. " + SHIFT + A", shell("assistant"))   -- asistente con IA local (si está encendido)
hl.bind(mod .. " + I", hl.dsp.exec_cmd("ranitax-centro ajustes"))
hl.bind(mod .. " + P", shell("personalize"))
hl.bind(mod .. " + C", shell("dashboard"))
hl.bind(mod .. " + Z", shell("snapLayouts"))
hl.bind(mod .. " + G", shell("gameMode"))
hl.bind(mod .. " + F1", hl.dsp.exec_cmd("ranitax-keys"))
hl.bind(mod .. " + period", hl.dsp.exec_cmd("rofi -modi emoji -show emoji"))
hl.bind("ALT + Tab", hl.dsp.window.cycle_next())
hl.bind(mod .. " + X", shell("session"))
hl.bind("CTRL + ALT + Delete", shell("session"))
hl.bind(mod .. " + W", shell("wallpapers"))
hl.bind("CTRL + SHIFT + Escape", hl.dsp.exec_cmd("ranitax-centro sistema"))
-- en el live, cerrar sesión vuelve al inicio de sesión de SDDM (salir sin más dejaba la consola negra)
local salirLive = "/usr/local/bin/ranitax-live-cerrar-sesion"
local okLive, fLive = pcall(function() return io and io.open(salirLive, "r") end)
if okLive and fLive then
    fLive:close()
    hl.bind(mod .. " + SHIFT + M", hl.dsp.exec_cmd(salirLive))
else
    hl.bind(mod .. " + SHIFT + M", hl.dsp.exit())
end
-- Fn+F5 en ASUS: siguiente perfil de ventilador
hl.bind("XF86Launch4", hl.dsp.exec_cmd("/usr/lib/ranitax/ranitax-ventilador"))
hl.bind("Print", hl.dsp.exec_cmd("ranitax-screenshot zona"))
hl.bind("SHIFT + Print", hl.dsp.exec_cmd("ranitax-screenshot completa"))
hl.bind(mod .. " + SHIFT + S", hl.dsp.exec_cmd("ranitax-screenshot editar"))

for _, d in ipairs({ "left", "right", "up", "down" }) do
    hl.bind(mod .. " + " .. d, hl.dsp.focus({ direction = d }))
end
for i = 1, 9 do
    hl.bind(mod .. " + " .. i, hl.dsp.focus({ workspace = i }))
    hl.bind(mod .. " + SHIFT + " .. i, hl.dsp.window.move({ workspace = i }))
end
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Volumen y brillo: la interfaz muestra el indicador en pantalla.
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true })
hl.bind("XF86AudioMicMute",      hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true })
hl.bind("XF86MonBrightnessUp",   shell("brightnessUp"),   { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", shell("brightnessDown"), { locked = true, repeating = true })
-- Luz del teclado (portátiles con «*::kbd_backlight», como los ROG): la interfaz la sube, la baja y lo recuerda.
hl.bind("XF86KbdBrightnessUp",   hl.dsp.exec_cmd("qs -c ranitax ipc call kbdlight up"),    { locked = true })
hl.bind("XF86KbdBrightnessDown", hl.dsp.exec_cmd("qs -c ranitax ipc call kbdlight down"),  { locked = true })
hl.bind("XF86KbdLightOnOff",     hl.dsp.exec_cmd("qs -c ranitax ipc call kbdlight cycle"), { locked = true })
-- Música y vídeo (Spotify, navegador, Celluloid…).
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true })
