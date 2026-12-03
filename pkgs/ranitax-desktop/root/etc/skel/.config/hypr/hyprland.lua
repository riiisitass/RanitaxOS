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
local menu     = "rofi -show drun"

hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

---- Arranque de la sesión ----
hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP HYPRLAND_INSTANCE_SIGNATURE")
    hl.exec_cmd("systemctl --user start hyprpolkitagent")
    -- Programas de /etc/xdg/autostart (applet de red, ribbit steam dgpu…)
    hl.exec_cmd("systemctl --user start xdg-desktop-autostart.target")
    hl.exec_cmd("hyprpaper")
    -- En el USB en vivo no se bloquea la pantalla (liveuser no tiene contraseña).
    hl.exec_cmd("[ -d /run/archiso ] || exec hypridle")
    hl.exec_cmd("waybar")
    hl.exec_cmd("swaync")
    hl.exec_cmd("gsettings set org.gnome.desktop.interface color-scheme prefer-dark")
    hl.exec_cmd("gsettings set org.gnome.desktop.interface gtk-theme Tokyonight-Dark")
    hl.exec_cmd("gsettings set org.gnome.desktop.interface icon-theme Papirus-Dark")
    hl.exec_cmd("gsettings set org.gnome.desktop.interface cursor-theme Bibata-Modern-Classic")
    hl.exec_cmd("gsettings set org.gnome.desktop.interface font-name 'Inter 11'")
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
        touchpad = { natural_scroll = true },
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

hl.layer_rule({ name = "blur-waybar", match = { namespace = "^waybar$" }, blur = true })
hl.layer_rule({ name = "blur-rofi",   match = { namespace = "^rofi$" },   blur = true })

---- Atajos ----
-- Super solo (al soltarlo): lanzador
hl.bind(mod .. " + SUPER_L", hl.dsp.exec_cmd("pkill rofi || " .. menu), { release = true })
hl.bind(mod .. " + Return", hl.dsp.exec_cmd(terminal))
hl.bind(mod .. " + E", hl.dsp.exec_cmd(files))
hl.bind(mod .. " + B", hl.dsp.exec_cmd("librewolf"))
hl.bind(mod .. " + L", hl.dsp.exec_cmd("loginctl lock-session"))
hl.bind(mod .. " + Q", hl.dsp.window.close())
hl.bind(mod .. " + F", hl.dsp.window.fullscreen())
hl.bind(mod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mod .. " + X", hl.dsp.exec_cmd("ranitax-power-menu"))
hl.bind(mod .. " + W", hl.dsp.exec_cmd("ranitax-wallpaper"))
hl.bind(mod .. " + N", hl.dsp.exec_cmd("swaync-client -t -sw"))
hl.bind(mod .. " + SHIFT + M", hl.dsp.exit())
-- Fn+F5 en ASUS: siguiente perfil de ventilador
hl.bind("XF86Launch4", hl.dsp.exec_cmd("asusctl profile next && notify-send -a ribbit '🐸 Ventilador' \"$(/usr/lib/ranitax/waybar-asus)\""))
hl.bind("Print", hl.dsp.exec_cmd("grim -g \"$(slurp)\" - | wl-copy && notify-send -a ribbit '🐸 Captura copiada'"))

for _, d in ipairs({ "left", "right", "up", "down" }) do
    hl.bind(mod .. " + " .. d, hl.dsp.focus({ direction = d }))
end
for i = 1, 5 do
    hl.bind(mod .. " + " .. i, hl.dsp.focus({ workspace = i }))
    hl.bind(mod .. " + SHIFT + " .. i, hl.dsp.window.move({ workspace = i }))
end
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl set 5%+"),                          { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 5%-"),                          { locked = true, repeating = true })
