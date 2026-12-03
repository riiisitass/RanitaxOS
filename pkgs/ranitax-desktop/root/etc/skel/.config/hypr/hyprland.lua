-- RanitaxOS: Hyprland 🐸 (Hyprland >= 0.55 se configura en Lua)
-- Este archivo es tuyo: ribbit update no lo toca. Para volver al de RanitaxOS: ribbit theme reset

-- Paleta rana (frogcam, base Tokyo Night). hyprlock usa la misma en colors.conf.
local c = {
    fondo = "rgb(1a1b26)", superficie = "rgb(24283b)", borde = "rgb(2f344d)",
    rana = "rgb(9ece6a)", azul = "rgb(7aa2f7)",
}

local mod      = "SUPER"
local terminal = "kitty"
local files    = "thunar"

hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

---- Arranque de la sesión ----
hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP HYPRLAND_INSTANCE_SIGNATURE")
    hl.exec_cmd("systemctl --user start hyprpolkitagent")
    -- Programas de /etc/xdg/autostart (applet de red, ribbit steam dgpu…)
    hl.exec_cmd("systemctl --user start xdg-desktop-autostart.target")
    -- En el USB en vivo no se bloquea la pantalla (liveuser no tiene contraseña).
    hl.exec_cmd("[ -d /run/archiso ] || exec hypridle")
    -- Interfaz Charca (Quickshell): barra, dock, fondo, paneles y notificaciones. Si falla, pasa a Waybar.
    hl.exec_cmd("ranitax-shell")
    -- Indicador en pantalla de volumen, brillo y Bloq Mayús (como GNOME o Windows).
    hl.exec_cmd("swayosd-server")
    -- Historial del portapapeles (Super+V).
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
    -- Bienvenida del primer inicio (no aparece en el USB en vivo ni después de "no volver a mostrar").
    hl.exec_cmd("ranitax-welcome")
    hl.exec_cmd("gsettings set org.gnome.desktop.interface color-scheme prefer-dark")
    hl.exec_cmd("gsettings set org.gnome.desktop.interface gtk-theme Tokyonight-Dark")
    hl.exec_cmd("gsettings set org.gnome.desktop.interface icon-theme WhiteSur-green-dark")
    hl.exec_cmd("gsettings set org.gnome.desktop.interface cursor-theme Bibata-Modern-Classic")
    hl.exec_cmd("gsettings set org.gnome.desktop.interface font-name 'Inter 11'")
    -- Color de acento verde rana en las apps GNOME (libadwaita).
    hl.exec_cmd("gsettings set org.gnome.desktop.interface accent-color green")
end)

hl.env("XCURSOR_THEME", "Bibata-Modern-Classic")
hl.env("XCURSOR_SIZE", "24")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("MOZ_ENABLE_WAYLAND", "1")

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
    },
    decoration = {
        rounding = 10,
        -- Las ventanas son opacas: el desenfoque solo se nota en la barra y el lanzador (layer_rule).
        blur = { enabled = true, size = 6, passes = 2 },
        shadow = { enabled = true, range = 12, color = c.fondo },
    },
    animations = { enabled = true },
    dwindle = { preserve_split = true },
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
hl.animation({ leaf = "workspaces", enabled = true, speed = 2,   bezier = "rana", style = "slide" })

-- Interfaz Charca (Quickshell): desenfoque detrás de la barra, el dock y los paneles; sin animación de Hyprland
-- en los paneles (los anima la propia interfaz) ni en el fondo.
hl.layer_rule({ name = "blur-charca", match = { namespace = "^ranitax-(barra|dock|avisos)$" }, blur = true, ignore_alpha = 0.2 })
hl.layer_rule({ name = "blur-paneles", match = { namespace = "^ranitax-(lanzador|centro|energia|atajos|fondos|portapapeles|bienvenida)$" }, blur = true, ignore_alpha = 0.05, no_anim = true })
hl.layer_rule({ name = "fondo-sin-anim", match = { namespace = "^ranitax-fondo$" }, no_anim = true })
hl.layer_rule({ name = "blur-waybar", match = { namespace = "^waybar$" }, blur = true })
hl.layer_rule({ name = "blur-rofi",   match = { namespace = "^rofi$" },   blur = true })
hl.layer_rule({ name = "blur-osd",    match = { namespace = "^swayosd$" }, blur = true })

-- Tres dedos en el touchpad: cambiar de escritorio (como GNOME y macOS).
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

---- Ventanas ----
-- Ventanas de ajustes y diálogos: flotantes y centradas, con un tamaño cómodo (como en GNOME o Mint).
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
-- Ventanas de "copiando archivos…" de Thunar y diálogos de abrir/guardar.
hl.window_rule({ name = "thunar-progreso", match = { class = "^(thunar)$", title = "^(Progreso de la operación|File Operation Progress)$" }, float = true, center = true })
hl.window_rule({ name = "dialogos-archivo", match = { title = "^(Abrir archivo|Guardar como|Open File|Save As)(.*)$" }, float = true, center = true })
-- Imagen dentro de imagen del navegador: flotante, fija en todos los escritorios.
hl.window_rule({ name = "pip", match = { title = "^(Picture-in-Picture|Imagen en imagen)$" }, float = true, pin = true })

---- Atajos ----
-- Super solo (al soltarlo): lanzador
-- Paneles de la interfaz Charca: atajos globales (respuesta inmediata). Los scripts ranitax-* hacen lo mismo
-- por IPC y, con la interfaz clásica, abren Rofi.
hl.bind(mod .. " + SUPER_L", hl.dsp.global("ranitax:lanzador"), { release = true })
hl.bind(mod .. " + Return", hl.dsp.exec_cmd(terminal))
hl.bind(mod .. " + E", hl.dsp.exec_cmd(files))
hl.bind(mod .. " + B", hl.dsp.exec_cmd("librewolf"))
hl.bind(mod .. " + L", hl.dsp.exec_cmd("loginctl lock-session"))
hl.bind(mod .. " + Q", hl.dsp.window.close())
hl.bind(mod .. " + F", hl.dsp.window.fullscreen())
hl.bind(mod .. " + T", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mod .. " + V", hl.dsp.global("ranitax:portapapeles"))
hl.bind(mod .. " + I", hl.dsp.global("ranitax:centro"))
hl.bind(mod .. " + F1", hl.dsp.global("ranitax:atajos"))
hl.bind(mod .. " + period", hl.dsp.exec_cmd("rofi -modi emoji -show emoji"))
hl.bind("ALT + Tab", hl.dsp.window.cycle_next())
hl.bind(mod .. " + X", hl.dsp.global("ranitax:energia"))
hl.bind(mod .. " + W", hl.dsp.global("ranitax:fondos"))
hl.bind(mod .. " + N", hl.dsp.global("ranitax:centro"))
hl.bind(mod .. " + SHIFT + M", hl.dsp.exit())
-- Fn+F5 en ASUS: siguiente perfil de ventilador
hl.bind("XF86Launch4", hl.dsp.exec_cmd("asusctl profile next && notify-send -a ribbit '🐸 Ventilador' \"$(/usr/lib/ranitax/waybar-asus)\""))
hl.bind("Print", hl.dsp.exec_cmd("ranitax-screenshot zona"))
hl.bind("SHIFT + Print", hl.dsp.exec_cmd("ranitax-screenshot completa"))
hl.bind(mod .. " + SHIFT + S", hl.dsp.exec_cmd("ranitax-screenshot editar"))

for _, d in ipairs({ "left", "right", "up", "down" }) do
    hl.bind(mod .. " + " .. d, hl.dsp.focus({ direction = d }))
end
for i = 1, 5 do
    hl.bind(mod .. " + " .. i, hl.dsp.focus({ workspace = i }))
    hl.bind(mod .. " + SHIFT + " .. i, hl.dsp.window.move({ workspace = i }))
end
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Volumen y brillo con indicador en pantalla (swayosd).
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("swayosd-client --output-volume raise --max-volume 100"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("swayosd-client --output-volume lower"),                  { locked = true, repeating = true })
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("swayosd-client --output-volume mute-toggle"),            { locked = true })
hl.bind("XF86AudioMicMute",      hl.dsp.exec_cmd("swayosd-client --input-volume mute-toggle"),             { locked = true })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("swayosd-client --brightness raise"),                     { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("swayosd-client --brightness lower"),                     { locked = true, repeating = true })
hl.bind("Caps_Lock",             hl.dsp.exec_cmd("sleep 0.1 && swayosd-client --caps-lock"),               { release = true })
-- Música y vídeo (Spotify, navegador, Celluloid…).
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true })
