#!/usr/bin/env bats
# ribbit tienda: catálogo (AppStream local + lista curada), detalle e instalar/desinstalar.

load helpers

setup() {
    setup_ribbit
    export XDG_CACHE_HOME="$BATS_TEST_TMPDIR/cache"
    AS="$RIBBIT_ROOT/var/lib/flatpak/appstream/flathub/x86_64/active"
    mkdir -p "$AS/icons/128x128" "$RIBBIT_ROOT/usr/share/applications"
    cp "$BATS_TEST_DIRNAME/fixtures/appstream.xml" "$AS/appstream.xml"
    : > "$AS/icons/128x128/com.spotify.Client.png"
    unset STUB_FLATPAKS STUB_FLATPAK_FAIL STUB_OWNED STUB_PACMAN_FAIL STUB_SI_USUARIO STUB_SYU_RC
}

# Línea «app» de un id en la salida.
fila() { grep -P "^app\t[a-z]+\t$1\t" <<<"$output"; }

@test "catalogo: Flathub del AppStream local en español, sin runtimes" {
    run "$RIBBIT" tienda catalogo --tsv
    echo "$output"
    [ "$status" -eq 0 ]
    [[ $(fila com.spotify.Client) == $'app\tflatpak\tcom.spotify.Client\tSpotify\tServicio de música en línea\tmultimedia\t0\t1\t'"$AS/icons/128x128/com.spotify.Client.png" ]]
    [[ $(fila net.veloren.airshipper) == $'app\tflatpak\tnet.veloren.airshipper\tAirshipper\t'*$'\tjuegos\t0\t0\t' ]]
    ! grep -q org.freedesktop.Platform <<<"$output" || false
}

@test "colecciones: destacados (de la columna destacada) y las curadas del TSV" {
    run "$RIBBIT" tienda colecciones --tsv
    echo "$output"
    [ "$status" -eq 0 ]
    # cada línea es «coleccion» con 4 campos y una lista de ids no vacía
    local l
    while IFS= read -r l; do
        [[ $l == coleccion$'\t'* ]] || { echo "mala línea: $l"; return 1; }
        [ "$(awk -F'\t' '{print NF}' <<<"$l")" -eq 4 ]
        [ -n "$(awk -F'\t' '{print $4}' <<<"$l")" ]
    done <<<"$output"
    # destacados sale de la columna destacada (steam=1) y las colecciones curadas existen
    grep -qP '^coleccion\tdestacados\tDestacados\t' <<<"$output"
    grep -qP '^coleccion\tdestacados\t[^\t]*\t.*steam' <<<"$output"
    grep -qxF $'coleccion\tesenciales\tEsenciales RanitaxOS\tlibreoffice-fresh,code,vlc,gimp,qbittorrent' <<<"$output"
    grep -qP '^coleccion\tgaming\tGaming\tsteam,' <<<"$output"
    grep -qP '^coleccion\tcreatividad\tCreatividad\tgimp,' <<<"$output"
}

@test "catalogo: cada línea tiene 9 campos y las conocidas son app o aviso" {
    run "$RIBBIT" tienda catalogo --tsv
    [ "$status" -eq 0 ]
    local l
    while IFS= read -r l; do
        [[ $l == app$'\t'* ]] || { echo "mala línea: $l"; return 1; }
        [ "$(awk -F'\t' '{print NF}' <<<"$l")" -eq 9 ]
    done <<<"$output"
}

@test "catalogo: marca instaladas (flatpak y repo) y destacadas de la lista curada" {
    export STUB_FLATPAKS="com.spotify.Client" STUB_INSTALLED="steam gimp"
    run "$RIBBIT" tienda catalogo --tsv
    [[ $(fila com.spotify.Client | cut -f7) == 1 ]]
    [[ $(fila steam) == $'app\trepo\tsteam\tSteam\t'*$'\tjuegos\t1\t1\tsteam' ]]
    [[ $(fila gimp | cut -f7,8) == $'1\t1' ]]
    [[ $(fila gparted | cut -f7,8) == $'0\t0' ]]
}

@test "catalogo: suma las apps del repo instaladas con .desktop visible" {
    printf '[Desktop Entry]\nType=Application\nName=Mi App\nName[es]=Mi aplicación\nComment=Hace algo\nIcon=miapp\nCategories=Office;\n' \
        > "$RIBBIT_ROOT/usr/share/applications/miapp.desktop"
    printf '[Desktop Entry]\nType=Application\nName=Oculta\nNoDisplay=true\nCategories=System;\n' \
        > "$RIBBIT_ROOT/usr/share/applications/oculta.desktop"
    printf '[Desktop Entry]\nType=Application\nName=Propia\nCategories=System;\n' \
        > "$RIBBIT_ROOT/usr/share/applications/ranitax-propia.desktop"
    printf '[Desktop Entry]\nType=Application\nName=Consola\nTerminal=true\nCategories=System;\n' \
        > "$RIBBIT_ROOT/usr/share/applications/consola.desktop"
    printf '[Desktop Entry]\nType=Application\nName=Instalador\nCategories=System;\n' \
        > "$RIBBIT_ROOT/usr/share/applications/calamares.desktop"
    export STUB_INSTALLED="miapp oculta ranitax-propia consola calamares" STUB_OWNED="miapp oculta ranitax-propia consola calamares"
    run "$RIBBIT" tienda catalogo --tsv
    echo "$output"
    [[ $(fila miapp) == $'app\trepo\tmiapp\tMi aplicación\tHace algo\ttrabajo\t1\t0\tmiapp' ]]
    local p
    for p in oculta ranitax-propia consola calamares; do [ -z "$(fila "$p")" ] || { echo "no debía salir: $p"; return 1; }; done
}

@test "catalogo: guarda la caché y la rehace si cambia el AppStream" {
    run "$RIBBIT" tienda catalogo --tsv
    local cache="$XDG_CACHE_HOME/ranitax/tienda.tsv"
    [ -f "$cache" ]
    grep -q '^#fuente' "$cache"
    sed -i 's/<name>Spotify</<name>Spotify Nuevo</' "$AS/appstream.xml"
    touch -d '+1 min' "$AS/appstream.xml"
    run "$RIBBIT" tienda catalogo --tsv
    [[ $(fila com.spotify.Client | cut -f4) == "Spotify Nuevo" ]]
}

@test "catalogo: sin AppStream avisa y sigue con el repo" {
    rm -f "$AS/appstream.xml"
    run "$RIBBIT" tienda catalogo --tsv
    [ "$status" -eq 0 ]
    [[ ${lines[0]} == aviso$'\t'* ]]
    [ -n "$(fila steam)" ]
}

@test "detalle flatpak: campos del AppStream, descripción en una línea" {
    run "$RIBBIT" tienda detalle flatpak com.spotify.Client --tsv
    echo "$output"
    [ "$status" -eq 0 ]
    grep -qxF $'campo\tnombre\tSpotify' <<<"$output"
    grep -qxF $'campo\tversion\t1.2.50' <<<"$output"
    grep -qxF $'campo\tlicencia\tLicenseRef-proprietary' <<<"$output"
    grep -qxF $'campo\tweb\thttps://www.spotify.com' <<<"$output"
    grep -qxF $'campo\tdescripcion\tEscucha música en línea.\\n- Listas\\n- Podcasts' <<<"$output"
}

@test "detalle repo: pacman -Si más la lista curada" {
    export STUB_SI="steam=1.0.0.85-1"
    run "$RIBBIT" tienda detalle repo steam --tsv
    echo "$output"
    [ "$status" -eq 0 ]
    grep -qxF $'campo\tnombre\tSteam' <<<"$output"
    grep -qxF $'campo\tversion\t1.0.0.85-1' <<<"$output"
    grep -qxF $'campo\ttamano\t12.5 MiB' <<<"$output"
}

@test "rechaza orígenes e identificadores raros (sin opciones ni rutas)" {
    for args in "detalle otro x --tsv" "detalle repo -x --tsv" "instalar repo ../x" "instalar flatpak a/b" "desinstalar repo --dd"; do
        run "$RIBBIT" tienda $args
        [ "$status" -eq 2 ] || { echo "aceptó: $args"; return 1; }
    done
    ! called "pacman -S" || false
    ! called "flatpak install" || false
}

@test "instalar flatpak: como usuario, descarga y luego instala, TSV y fin ok" {
    run "$RIBBIT" tienda instalar flatpak com.spotify.Client --progreso
    echo "$output"; calls
    [ "$status" -eq 0 ]
    called "flatpak install --system -y --noninteractive --no-deploy flathub com.spotify.Client"
    called "flatpak install --system -y --noninteractive flathub com.spotify.Client"
    [ "$(grep -c '^paso' <<<"$output")" -eq 3 ]
    [ "${lines[-1]}" = $'fin\tok\tcom.spotify.Client instalado' ]
    local l
    for l in "${lines[@]}"; do [[ $l =~ ^(paso|log|aviso|fin)$'\t' ]] || { echo "mala línea: $l"; return 1; }; done
}

@test "instalar flatpak con error: fin err y código 1" {
    export STUB_FLATPAK_FAIL=install
    run "$RIBBIT" tienda instalar flatpak com.spotify.Client --progreso
    [ "$status" -eq 1 ]
    [[ ${lines[-1]} == $'fin\terr\t'* ]]
}

@test "instalar repo: solo paquetes del repositorio, descarga y luego instala" {
    export STUB_SYU_RC=1
    run "$RIBBIT" tienda instalar repo steam --progreso
    [ "$status" -eq 1 ]
    [[ ${lines[-1]} == $'fin\terr\t'*"no está en los repositorios"* ]]
    export STUB_SI="steam=1.0-1"
    : > "$CALLS"
    run "$RIBBIT" tienda instalar repo steam --progreso
    calls
    [ "$status" -eq 0 ]
    [ "$(line_calls "pacman -Sw --noconfirm --needed steam")" -lt "$(line_calls "pacman -S --noconfirm --needed steam")" ]
}

@test "instalar repo en el live: lee la lista de paquetes antes (archiso la borra) y no actualiza el resto" {
    mkdir -p "$RIBBIT_ROOT/run/archiso"
    export STUB_SI="steam=1.0-1"
    run "$RIBBIT" tienda instalar repo steam --progreso
    calls
    [ "$status" -eq 0 ]
    [ "$(line_calls "pacman -Sy")" -lt "$(line_calls "pacman -Sw --noconfirm --needed steam")" ]
    ! called "pacman -Syu" || false
}

@test "instalar repo en el live sin lista de paquetes: mensaje claro, sin instalar" {
    mkdir -p "$RIBBIT_ROOT/run/archiso"
    export STUB_SY_RC=1 STUB_SI="steam=1.0-1"
    run "$RIBBIT" tienda instalar repo steam --progreso
    [ "$status" -eq 1 ]
    [[ ${lines[-1]} == $'fin\terr\tNo se pudo leer la lista de paquetes'* ]]
    ! called "pacman -S --noconfirm" || false
}

@test "instalar repo con listas viejas: pone al día todo junto (nunca -Sy solo)" {
    run "$RIBBIT" tienda instalar repo steam --progreso
    calls
    [ "$status" -eq 0 ]
    [[ ${lines[-1]} == $'fin\tok\tsteam instalado' ]]
    called "pacman -Syu --noconfirm --needed steam"
    ! grep -qx 'pacman -Sy' "$CALLS" || false
}

@test "detalle repo sin listas del sistema (live): las lee en la caché del usuario con fakeroot" {
    export STUB_SI_USUARIO="steam=1.0.0.85-1"
    run "$RIBBIT" tienda detalle repo steam --tsv
    calls
    [ "$status" -eq 0 ]
    grep -qxF $'campo\tversion\t1.0.0.85-1' <<<"$output"
    called "fakeroot -- pacman -Sy --dbpath $XDG_CACHE_HOME/ranitax/pacman-db --logfile /dev/null"
    [ -L "$XDG_CACHE_HOME/ranitax/pacman-db/local" ]
    ! grep -qx 'pacman -Sy' "$CALLS" || false
}

@test "detalle repo: si tampoco está en las listas del usuario, «no está en los repositorios»" {
    run "$RIBBIT" tienda detalle repo noexiste --tsv
    [ "$status" -ne 0 ]
    [[ $output == *"no está en los repositorios"* ]]
}

@test "desinstalar repo: protege el sistema y no fuerza dependencias" {
    export STUB_INSTALLED="ribbit linux-cachyos ranitax-desktop gimp"
    for p in ribbit linux-cachyos ranitax-desktop base; do
        run "$RIBBIT" tienda desinstalar repo "$p" --progreso
        [ "$status" -eq 1 ] || { echo "desinstaló $p"; return 1; }
    done
    ! called "pacman -Rns" || false
    run "$RIBBIT" tienda desinstalar repo gimp --progreso
    [ "$status" -eq 0 ]
    called "pacman -Rns --noconfirm gimp"
    ! grep -q -- '-dd' "$CALLS" || false
}

@test "desinstalar protegido: bloquea SIEMPRE con el mensaje de RanitaxOS, sin tocar pacman" {
    # incluye comodines (ranitax-*, linux-cachyos-*) y nombres exactos; incluso si figuran instalados
    export STUB_INSTALLED="ranitax-interfaz linux-cachyos-lts hyprland quickshell sddm calamares sbctl grub pacman systemd"
    for p in ranitax-interfaz linux-cachyos-lts hyprland quickshell sddm calamares sbctl grub pacman systemd base; do
        run "$RIBBIT" tienda desinstalar repo "$p" --progreso
        [ "$status" -eq 1 ] || { echo "no bloqueó $p"; return 1; }
        [[ ${lines[-1]} == $'fin\terr\t'*"es parte de RanitaxOS"* ]] || { echo "mensaje erróneo para $p: ${lines[-1]}"; return 1; }
    done
    ! called "pacman -Rns" || false
}

@test "desinstalar app legítima con nombre parecido a protegido NO se bloquea" {
    # grub-customizer / python-systemd / hyprpaper no son componentes de RanitaxOS
    export STUB_INSTALLED="grub-customizer python-systemd hyprpaper"
    for p in grub-customizer python-systemd hyprpaper; do
        : > "$CALLS"
        run "$RIBBIT" tienda desinstalar repo "$p" --progreso
        [ "$status" -eq 0 ] || { echo "bloqueó de más: $p"; return 1; }
        called "pacman -Rns --noconfirm $p"
    done
}

@test "desinstalar repo que otro necesita: fin err con la explicación" {
    export STUB_INSTALLED="gimp" STUB_PACMAN_FAIL=-Rns
    run "$RIBBIT" tienda desinstalar repo gimp --progreso
    [ "$status" -eq 1 ]
    [[ ${lines[-1]} == $'fin\terr\t'*"otro paquete"* ]]
}

@test "actualizar: refresca el AppStream de Flathub y rehace la caché" {
    run "$RIBBIT" tienda actualizar
    [ "$status" -eq 0 ]
    called "flatpak update --appstream --system flathub"
    [ -f "$XDG_CACHE_HOME/ranitax/tienda.tsv" ]
}

line_calls() { grep -nF -- "$1" "$CALLS" | head -1 | cut -d: -f1; }

@test "instalar sin internet: dice «Sin conexión a internet» (no «no está en los repositorios») y no instala" {
    export STUB_NET=fail STUB_SI="steam=1.0-1"
    run "$RIBBIT" tienda instalar repo steam --progreso
    [ "$status" -eq 1 ]
    [[ ${lines[-1]} == $'fin\terr\tSin conexión a internet — Conéctate a una red para buscar o instalar aplicaciones.' ]]
    ! called "pacman -S" || false
    run "$RIBBIT" tienda instalar flatpak com.spotify.Client --progreso
    [ "$status" -eq 1 ]
    [[ ${lines[-1]} == *"Sin conexión a internet"* ]]
    ! called "flatpak install" || false
}

@test "instalar con NetworkManager sin conectividad (nmcli: none): aviso inmediato" {
    export STUB_NMCLI=none
    run "$RIBBIT" tienda instalar flatpak com.spotify.Client --progreso
    [ "$status" -eq 1 ]
    [[ ${lines[-1]} == *"Sin conexión a internet"* ]]
    ! called "curl" || false
    ! called "flatpak install" || false
}

