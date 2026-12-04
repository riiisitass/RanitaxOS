#!/usr/bin/env bats
# ranitax-fondos-indice: índice TSV de fondos (sistema, carpetas propias y Wallpaper Engine).

setup() {
    IDX="python3 $BATS_TEST_DIRNAME/../../pkgs/ranitax-interfaz/bin/ranitax-fondos-indice"
    export HOME="$BATS_TEST_TMPDIR/home" XDG_CACHE_HOME="$BATS_TEST_TMPDIR/cache"
    export RANITAX_WALLPAPERS="$BATS_TEST_TMPDIR/sys"
    mkdir -p "$RANITAX_WALLPAPERS/thumbs" "$RANITAX_WALLPAPERS/animados" "$HOME/Imágenes/fondos"
    touch "$RANITAX_WALLPAPERS/charca.png" "$RANITAX_WALLPAPERS/thumbs/charca.jpg" \
          "$RANITAX_WALLPAPERS/animados/aurora.mp4" "$RANITAX_WALLPAPERS/notas.txt" \
          "$HOME/Imágenes/fondos/playa.jpg" "$HOME/Imágenes/fondos/.oculto.png"
    W="$HOME/.local/share/Steam/steamapps/workshop/content/431960"
    proyecto 100 '{"type":"video","file":"ola.mp4","preview":"preview.gif","title":"Ola\tazul"}' ola.mp4 preview.gif
    proyecto 200 '{"type":"scene","file":"scene.json","title":"Escena"}' scene.json
    proyecto 300 '{"type":"Video","file":"falta.mp4","title":"Incompleto"}'
    proyecto 400 '{"type":"web","file":"index.html"}' index.html
}

proyecto() {  # <id> <project.json> [archivos...]
    local d="$W/$1"
    mkdir -p "$d"
    printf '%s' "$2" > "$d/project.json"
    shift 2
    for f in "$@"; do touch "$d/$f"; done
}

@test "sistema: imágenes con su miniatura, videos de animados y nada que no sea fondo" {
    run $IDX
    echo "$output"
    [ "$status" -eq 0 ]
    [[ $output == *$'sistema\t'"$RANITAX_WALLPAPERS/charca.png"$'\t'"$RANITAX_WALLPAPERS/thumbs/charca.jpg"$'\tcharca\timagen'* ]]
    [[ $output == *$'sistema\t'"$RANITAX_WALLPAPERS/animados/aurora.mp4"$'\t\taurora\tvideo'* ]]
    [[ $output != *"notas.txt"* ]]
    [ "${lines[-1]}" = $'#omitidos\t0' ]
}

@test "carpeta propia: la imagen sirve de miniatura y los ocultos no entran" {
    run $IDX "$HOME/Imágenes/fondos"
    [[ $output == *$'carpeta\t'"$HOME/Imágenes/fondos/playa.jpg"$'\t'"$HOME/Imágenes/fondos/playa.jpg"$'\tplaya\timagen'* ]]
    [[ $output != *".oculto"* ]]
}

@test "workshop: solo videos existentes, con vista previa y título sin tabuladores; el resto se cuenta" {
    run $IDX --workshop
    echo "$output"
    [[ $output == *$'workshop\t'"$W/100/ola.mp4"$'\t'"$W/100/preview.gif"$'\tOla azul\tvideo'* ]]
    [[ $output != *"Escena"* && $output != *"Incompleto"* && $output != *"index.html"* ]]
    [ "${lines[-1]}" = $'#omitidos\t3' ]
}

@test "sin --workshop no lee Steam" {
    run $IDX
    [[ $output != *"workshop"* ]]
}

@test "cada línea tiene 5 columnas con origen y tipo válidos" {
    run $IDX --workshop "$HOME/Imágenes/fondos"
    # la miniatura puede ir vacía: se separa con awk (read con IFS=TAB junta tabuladores seguidos)
    malas=$(grep -v '^#omitidos' <<<"$output" | awk -F'\t' 'NF != 5 || $1 !~ /^(sistema|carpeta|workshop)$/ || $5 !~ /^(imagen|video)$/ || $2 == "" || $4 == ""')
    [ -z "$malas" ] || { echo "malas líneas: $malas"; return 1; }
}

@test "caché: se reutiliza sin cambios y se rehace al agregar un fondo" {
    run $IDX "$HOME/Imágenes/fondos"
    [ -f "$XDG_CACHE_HOME/ranitax/fondos.tsv" ]
    primero=$output
    run $IDX "$HOME/Imágenes/fondos"
    [ "$output" = "$primero" ]
    sleep 1
    touch "$HOME/Imágenes/fondos/bosque.png"
    run $IDX "$HOME/Imágenes/fondos"
    [[ $output == *"bosque.png"* ]]
}

@test "opción desconocida es uso incorrecto" {
    run $IDX --todo
    [ "$status" -eq 2 ]
}
