# shellcheck shell=bash
# ribbit tienda: datos y acciones de Ranitax Store (TSV para la interfaz).
#   catalogo --tsv                              «app<TAB>origen<TAB>id<TAB>nombre<TAB>resumen<TAB>categoria<TAB>instalada<TAB>destacada<TAB>icono»
#   colecciones --tsv                           «coleccion<TAB>clave<TAB>título<TAB>id,id,…» (portada: destacados + colecciones curadas)
#   detalle <origen> <id> --tsv                 «campo<TAB>clave<TAB>valor»
#   instalar|desinstalar <origen> <id> [--progreso]
#   actualizar                                  Refresca el AppStream de Flathub y rehace la caché.
# Flatpak va como usuario (Flathub es --system; polkit autoriza a wheel). El repo necesita root (pkexec).

_TIENDA_APPSTREAM=var/lib/flatpak/appstream/flathub/x86_64/active/appstream.xml
# Paquetes que la tienda nunca desinstala.
_TIENDA_PROTEGIDOS='^(base|base-devel|linux-firmware|linux-cachyos.*|ribbit|ranitax-.*|pacman|systemd|grub|sbctl|hyprland|quickshell|calamares|sddm)$'

_tienda_uso() { ribbit_say err "Uso: ribbit tienda catalogo --tsv | colecciones --tsv | detalle <origen> <id> --tsv | instalar|desinstalar <origen> <id> [--progreso] | actualizar"; exit 2; }

_tienda_cache() { echo "${XDG_CACHE_HOME:-$HOME/.cache}/ranitax/tienda.tsv"; }

_tienda_appstream() {
    local a=$RIBBIT_ROOT/$_TIENDA_APPSTREAM
    if [[ -f $a ]]; then echo "$a"
    elif [[ -f $a.gz ]]; then echo "$a.gz"
    fi
}

_tienda_py() { python3 "$RIBBIT_LIB/ribbit-tienda.py" "$@"; }

# <origen> <id>: sale 2 si no son válidos (nunca opciones ni rutas).
_tienda_validar() {
    [[ $1 == flatpak || $1 == repo ]] || { ribbit_say err "Origen desconocido: «$1» (flatpak o repo)."; exit 2; }
    [[ $2 =~ ^[A-Za-z0-9][A-Za-z0-9._+-]*$ ]] || { ribbit_say err "Identificador no válido: «$2»."; exit 2; }
}

_tienda_catalogo() {
    [[ ${1:-} == --tsv && $# -eq 1 ]] || _tienda_uso
    local tmp
    tmp=$(mktemp -d) || ribbit_die "No se pudo crear una carpeta temporal."
    # shellcheck disable=SC2064
    trap "rm -rf '$tmp'" EXIT
    if command -v flatpak >/dev/null; then
        flatpak list --app --columns=application 2>/dev/null > "$tmp/flatpaks"
    fi
    pacman -Qq 2>/dev/null > "$tmp/paquetes"
    local desktops=("$RIBBIT_ROOT"/usr/share/applications/*.desktop)
    if [[ -e ${desktops[0]} ]]; then
        LC_ALL=C pacman -Qo "${desktops[@]#"$RIBBIT_ROOT"}" 2>/dev/null > "$tmp/propietarios"
    fi
    _tienda_py catalogo --root "$RIBBIT_ROOT" --curada "$RIBBIT_LIB/tienda-curada.tsv" --cache "$(_tienda_cache)" \
        --appstream "$(_tienda_appstream)" --flatpaks "$tmp/flatpaks" --paquetes "$tmp/paquetes" \
        --propietarios "$tmp/propietarios"
}

# Colecciones curadas de la portada: «coleccion<TAB>clave<TAB>título<TAB>id,id,…» (no necesita red ni caché).
_tienda_colecciones() {
    [[ ${1:-} == --tsv && $# -eq 1 ]] || _tienda_uso
    _tienda_py colecciones --curada "$RIBBIT_LIB/tienda-curada.tsv"
}

# Campo de «pacman -Si/-Qi» (en inglés con LC_ALL=C).
_tienda_campo_pacman() { awk -F' *: ' -v c="$1" '$1 == c {sub(/^[^:]*: */, ""); print; exit}'; }

_tienda_detalle() {
    (($# == 3)) && [[ $3 == --tsv ]] || _tienda_uso
    _tienda_validar "$1" "$2"
    if [[ $1 == flatpak ]]; then
        _tienda_py detalle --cache "$(_tienda_cache)" --appstream "$(_tienda_appstream)" --id "$2"
        return
    fi
    local info curada nombre resumen
    info=$(LC_ALL=C pacman -Si "$2" 2>/dev/null) || info=$(LC_ALL=C pacman -Qi "$2" 2>/dev/null) || {
        ribbit_has_network || ribbit_die "$_TIENDA_SIN_RED"
        ribbit_die "El paquete «$2» no está en los repositorios."
    }
    curada=$(awk -F'\t' -v id="$2" '$1 == "repo" && $2 == id' "$RIBBIT_LIB/tienda-curada.tsv")
    nombre=$(cut -f5 <<<"$curada")
    resumen=$(cut -f6 <<<"$curada")
    ribbit_tsv campo nombre "${nombre:-$2}"
    [[ -n $resumen ]] && ribbit_tsv campo resumen "$resumen"
    ribbit_tsv campo descripcion "$(_tienda_campo_pacman Description <<<"$info")"
    ribbit_tsv campo version "$(_tienda_campo_pacman Version <<<"$info")"
    ribbit_tsv campo licencia "$(_tienda_campo_pacman Licenses <<<"$info")"
    ribbit_tsv campo tamano "$(_tienda_campo_pacman 'Installed Size' <<<"$info")"
    ribbit_tsv campo web "$(_tienda_campo_pacman URL <<<"$info")"
}

# Sin internet no se puede buscar ni instalar: se dice eso (y no que la app «no está en los repositorios»).
_TIENDA_SIN_RED="Sin conexión a internet — Conéctate a una red para buscar o instalar aplicaciones."
_tienda_red_o_die() {
    if command -v nmcli >/dev/null; then
        case $(timeout 8 nmcli -t networking connectivity check 2>/dev/null) in
            none | limited | portal) ribbit_paso_die "$_TIENDA_SIN_RED" ;;
        esac
    fi
    ribbit_has_network || ribbit_paso_die "$_TIENDA_SIN_RED"
}

# Ajustes puntuales para Flatpaks sensibles a Wayland con gráfica híbrida/NVIDIA.
_tienda_post_install_flatpak() {
    local id=$1
    case $id in
        org.vinegarhq.Sober)
            if [[ -e /dev/dri/ranitax-dgpu || -d /proc/driver/nvidia ]]; then
                flatpak override --user --nosocket=wayland --socket=x11 org.vinegarhq.Sober 2>/dev/null || true
            fi
            ;;
    esac
}

_tienda_accion() {  # instalar|desinstalar <origen> <id> [--progreso]
    local accion=$1; shift
    (($# == 2 || $# == 3)) || _tienda_uso
    if (($# == 3)); then [[ $3 == --progreso ]] || _tienda_uso; RIBBIT_PROGRESO=1; fi
    _tienda_validar "$1" "$2"
    local origen=$1 id=$2
    if [[ $origen == repo ]]; then
        local reexec=("$accion" "$origen" "$id")
        ((RIBBIT_PROGRESO)) && reexec+=(--progreso)
        ribbit_need_root "${reexec[@]}"
    fi

    ribbit_paso preparar "Preparando $id"
    [[ $accion == instalar ]] && _tienda_red_o_die
    if [[ $origen == flatpak ]]; then
        command -v flatpak >/dev/null || ribbit_paso_die "Flatpak no está instalado."
        if [[ $accion == instalar ]]; then
            ribbit_paso descargar "Descargando $id"
            ribbit_run flatpak install --system -y --noninteractive --no-deploy flathub "$id" ||
                ribbit_paso_die "No se pudo descargar $id de Flathub."
            ribbit_paso instalar "Instalando $id"
            ribbit_run flatpak install --system -y --noninteractive flathub "$id" ||
                ribbit_paso_die "No se pudo instalar $id."
            _tienda_post_install_flatpak "$id"
        else
            ribbit_paso instalar "Desinstalando $id"
            ribbit_run flatpak uninstall -y --noninteractive "$id" || ribbit_paso_die "No se pudo desinstalar $id."
        fi
    elif [[ $accion == instalar ]]; then
        pacman -Si "$id" >/dev/null 2>&1 || ribbit_paso_die "El paquete «$id» no está en los repositorios."
        ribbit_paso descargar "Descargando $id"
        ribbit_run pacman -Sw --noconfirm --needed "$id" || ribbit_paso_die "No se pudo descargar $id."
        ribbit_paso instalar "Instalando $id"
        ribbit_run pacman -S --noconfirm --needed "$id" || ribbit_paso_die "No se pudo instalar $id."
    else
        [[ $id =~ $_TIENDA_PROTEGIDOS ]] && ribbit_paso_die "$id es parte de RanitaxOS: no se desinstala desde la tienda."
        pacman -Q "$id" >/dev/null 2>&1 || ribbit_paso_die "$id no está instalado."
        ribbit_paso instalar "Desinstalando $id"
        ribbit_run pacman -Rns --noconfirm "$id" ||
            ribbit_paso_die "pacman no pudo desinstalar $id (puede que otro paquete lo necesite)."
    fi

    local hecho=instalado
    [[ $accion == desinstalar ]] && hecho=desinstalado
    if ((RIBBIT_PROGRESO)); then ribbit_tsv fin ok "$id $hecho"
    else ribbit_say ok "$id $hecho."; fi
}

_tienda_actualizar() {
    (($# == 0)) || _tienda_uso
    command -v flatpak >/dev/null || ribbit_die "Flatpak no está instalado."
    ribbit_has_network || ribbit_die "$_TIENDA_SIN_RED"
    flatpak update --appstream --system flathub >/dev/null || ribbit_die "No se pudo descargar el catálogo de Flathub."
    rm -f "$(_tienda_cache)"
    _tienda_catalogo --tsv >/dev/null
    ribbit_say ok "Catálogo actualizado."
}

cmd_tienda() {
    local orden=${1:-}
    (($#)) && shift
    case $orden in
        catalogo) _tienda_catalogo "$@" ;;
        colecciones) _tienda_colecciones "$@" ;;
        detalle) _tienda_detalle "$@" ;;
        instalar | desinstalar) _tienda_accion "$orden" "$@" ;;
        actualizar) _tienda_actualizar "$@" ;;
        *) _tienda_uso ;;
    esac
}
