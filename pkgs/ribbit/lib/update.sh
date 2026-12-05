# shellcheck shell=bash
# ribbit update [--from <carpeta>] [--progreso]
# --progreso: stdout solo con líneas TSV para la interfaz (paso, log, aviso y fin al final).

UPD_PROGRESO=0

_upd_tsv() { local IFS=$'\t'; printf '%s\n' "$*"; }

_upd_paso() {
    if ((UPD_PROGRESO)); then _upd_tsv paso "$1" "$2"; else ribbit_say info "$2"; fi
}

_upd_aviso() {
    if ((UPD_PROGRESO)); then _upd_tsv aviso "$1"; else ribbit_say warn "$1"; fi
}

_upd_die() {
    if ((UPD_PROGRESO)); then _upd_tsv fin err "$1"; exit 1; fi
    ribbit_die "$1"
}

# Ejecuta un comando; con --progreso cada línea de su salida sale como «log».
_upd_run() {
    if ((UPD_PROGRESO)); then
        "$@" 2>&1 | while IFS= read -r linea; do _upd_tsv log "${linea//$'\t'/ }"; done
        return "${PIPESTATUS[0]}"
    fi
    "$@"
}

# Comprueba que cada kernel CachyOS que sube tenga su módulo NVIDIA con la misma versión en los repos.
_update_check_nvidia() {
    local pkg _vieja flecha nueva modulo ver_mod
    while read -r pkg _vieja flecha nueva; do
        [[ $flecha == '->' ]] || continue
        case $pkg in linux-cachyos | linux-cachyos-lts) ;; *) continue ;; esac
        modulo="$pkg-nvidia-open"
        # Sin el módulo instalado no puede haber desajuste.
        pacman "${PACCONF[@]}" -Q "$modulo" &>/dev/null || continue
        ver_mod=$(LC_ALL=C pacman "${PACCONF[@]}" -Si "$modulo" 2>/dev/null | awk -F' : ' '/^Version/{print $2; exit}')
        if [[ $ver_mod != "$nueva" ]]; then
            _upd_die "El módulo NVIDIA para el kernel $nueva aún no está publicado. Hoy no se actualiza nada; prueba mañana."
        fi
    done < <(pacman "${PACCONF[@]}" -Qu 2>/dev/null)
}

# pacman.conf temporal con solo [options] del sistema y [ranitax] apuntando a la carpeta del USB.
_update_from_conf() {
    local dir=$1 conf
    conf=$(mktemp --suffix=.conf /tmp/ribbit-pacman.XXXXXX)
    awk '/^\[options\]/{o=1} /^\[/ && !/^\[options\]/{o=0} o' "$RIBBIT_ROOT/etc/pacman.conf" > "$conf"
    printf '\n[ranitax]\nSigLevel = Required\nServer = file://%s\n' "$dir" >> "$conf"
    echo "$conf"
}

cmd_update() {
    local from=''
    while (($#)); do
        case $1 in
            --from)
                [[ -n ${2:-} ]] || { ribbit_say err "Falta la carpeta: ribbit update --from <carpeta>"; exit 2; }
                from=$(readlink -f "$2"); shift 2 ;;
            --progreso) UPD_PROGRESO=1; shift ;;
            *) ribbit_say err "Opción desconocida: $1"; exit 2 ;;
        esac
    done
    local reexec=()
    [[ -n $from ]] && reexec=(--from "$from")
    ((UPD_PROGRESO)) && reexec+=(--progreso)
    ribbit_need_root "${reexec[@]}"

    PACCONF=()
    if [[ -n $from ]]; then
        [[ -f $from/ranitax.db ]] || _upd_die "En $from no hay un repositorio [ranitax] (falta ranitax.db)."
        [[ -f $from/ranitax.db.sig ]] || _upd_die "El repositorio de $from no está firmado: no se usa."
        PACCONF=(--config "$(_update_from_conf "$from")")
    elif ! ribbit_has_network; then
        _upd_die "No hay internet."
    fi

    local lck="$RIBBIT_ROOT/var/lib/pacman/db.lck"
    [[ -e $lck ]] && _upd_die "Pacman está ocupado: existe $lck. Si no hay otra actualización en curso, bórralo."

    _upd_paso buscar "Buscando actualizaciones…"
    _upd_run pacman "${PACCONF[@]}" -Sy || _upd_die "No se pudo leer la lista de paquetes."
    _update_check_nvidia

    if ribbit_is_live; then
        # El live no tiene configuración de snapper: la crea el instalador en el sistema instalado.
        export SNAP_PAC_SKIP=y
        _upd_aviso "Sesión en vivo: sin instantánea."
    else
        _upd_paso instantanea "Creando una instantánea antes de actualizar…"
        snapper -c root create -d "ribbit update" >/dev/null 2>&1 ||
            _upd_die "No se pudo crear la instantánea. No se actualiza nada."
    fi

    _upd_paso paquetes "Actualizando paquetes…"
    _upd_run pacman "${PACCONF[@]}" -Su --noconfirm || _upd_die "pacman falló. Puedes volver atrás con: ribbit rollback"

    if [[ -z $from ]]; then
        if command -v paru >/dev/null; then
            if ((UPD_PROGRESO)); then
                _upd_aviso "Los paquetes de AUR se actualizan desde la terminal con: ribbit update"
            else
                ribbit_as_user paru -Sua --noconfirm || ribbit_say warn "paru no pudo actualizar los paquetes de AUR."
            fi
        fi
        if command -v flatpak >/dev/null; then
            _upd_paso flatpak "Actualizando Flatpak…"
            _upd_run flatpak update -y --noninteractive || _upd_aviso "Flatpak no pudo actualizar."
        fi
        if command -v fwupdmgr >/dev/null; then
            _upd_paso firmware "Consultando el firmware…"
            fwupdmgr refresh >/dev/null 2>&1
            _upd_run fwupdmgr get-updates
            case $? in 0 | 2) ;; *) _upd_aviso "No se pudo consultar el firmware (fwupd)." ;; esac
        fi
    fi

    if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
        local errores
        errores=$(ribbit_as_user hyprctl configerrors 2>&1)
        if [[ -n $errores && $errores != *"no errors"* ]]; then
            _upd_aviso "La configuración de Hyprland tiene errores tras actualizar:"
            if ((UPD_PROGRESO)); then
                while IFS= read -r linea; do _upd_tsv log "$linea"; done <<<"$errores"
            else
                printf '%s\n' "$errores" >&2
            fi
        fi
    elif ! ((UPD_PROGRESO)); then
        ribbit_say info "Sin sesión de Hyprland: no se revisa su configuración."
    fi
    if ((UPD_PROGRESO)); then
        _upd_paso fin "Sistema actualizado."
        _upd_tsv fin ok "Sistema actualizado."
    else
        ribbit_say ok "Sistema actualizado."
    fi
}
