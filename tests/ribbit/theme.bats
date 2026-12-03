#!/usr/bin/env bats
# ribbit theme reset (Task 5).
load helpers

setup() {
    setup_ribbit
    export HOME="$BATS_TEST_TMPDIR/home"; unset XDG_CONFIG_HOME
    S="$RIBBIT_ROOT/etc/skel/.config"; mkdir -p "$S/hypr" "$S/waybar" "$HOME/.config/hypr" "$HOME/.config/otra-app"
    echo nuevo > "$S/hypr/hyprland.conf"; echo nuevo > "$S/waybar/config.jsonc"; echo nuevo > "$S/starship.toml"
    echo mio > "$HOME/.config/hypr/hyprland.conf"; echo mio > "$HOME/.config/hypr/extra.conf"
    echo intacto > "$HOME/.config/otra-app/x"
}

@test "theme reset crea el backup antes de copiar y no toca otra-app" {
    run "$RIBBIT" theme reset
    [ "$status" -eq 0 ]
    b=$(ls -d "$HOME"/.config.ribbit-backup-* | head -1)
    [ "$(cat "$b/hypr/hyprland.conf")" = mio ]
    [ "$(cat "$b/hypr/extra.conf")" = mio ]
    [ "$(cat "$HOME/.config/hypr/hyprland.conf")" = nuevo ]
    [ "$(cat "$HOME/.config/waybar/config.jsonc")" = nuevo ]
    [ "$(cat "$HOME/.config/starship.toml")" = nuevo ]
    [ "$(cat "$HOME/.config/otra-app/x")" = intacto ]
    [ ! -e "$b/otra-app" ]
}

@test "theme reset deja la carpeta igual que skel (sin restos)" {
    run "$RIBBIT" theme reset
    [ ! -e "$HOME/.config/hypr/extra.conf" ]
}

@test "theme sin reset sale 2" {
    run "$RIBBIT" theme
    [ "$status" -eq 2 ]
}
