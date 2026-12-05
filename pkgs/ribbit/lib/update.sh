# shellcheck shell=bash
# ribbit update [--from <carpeta>] [--progreso]
# --progreso: stdout solo con líneas TSV para la interfaz (paso, log, aviso y fin al final).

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
            ribbit_paso_die "El módulo NVIDIA para el kernel $nueva aún no está publicado. Hoy no se actualiza nada; prueba mañana."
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
            --progreso) RIBBIT_PROGRESO=1; shift ;;
            *) ribbit_say err "Opción desconocida: $1"; exit 2 ;;
        esac
    done
    local reexec=()
    [[ -n $from ]] && reexec=(--from "$from")
    ((RIBBIT_PROGRESO)) && reexec+=(--progreso)
    ribbit_need_root "${reexec[@]}"

    PACCONF=()
    if [[ -n $from ]]; then
        [[ -f $from/ranitax.db ]] || ribbit_paso_die "En $from no hay un repositorio [ranitax] (falta ranitax.db)."
        [[ -f $from/ranitax.db.sig ]] || ribbit_paso_die "El repositorio de $from no está firmado: no se usa."
        PACCONF=(--config "$(_update_from_conf "$from")")
    elif ! ribbit_has_network; then
        ribbit_paso_die "No hay internet."
    fi

    local lck="$RIBBIT_ROOT/var/lib/pacman/db.lck"
    [[ -e $lck ]] && ribbit_paso_die "Pacman está ocupado: existe $lck. Si no hay otra actualización en curso, bórralo."

    ribbit_paso buscar "Buscando actualizaciones…"
    ribbit_run pacman "${PACCONF[@]}" -Sy || ribbit_paso_die "No se pudo leer la lista de paquetes."
    _update_check_nvidia

    if ribbit_is_live; then
        # El live no tiene configuración de snapper: la crea el instalador en el sistema instalado.
        export SNAP_PAC_SKIP=y
        ribbit_aviso "Sesión en vivo: sin instantánea."
    else
        ribbit_paso instantanea "Creando una instantánea antes de actualizar…"
        snapper -c root create -d "ribbit update" >/dev/null 2>&1 ||
            ribbit_paso_die "No se pudo crear la instantánea. No se actualiza nada."
    fi

    ribbit_paso paquetes "Actualizando paquetes…"
    ribbit_run pacman "${PACCONF[@]}" -Su --noconfirm || ribbit_paso_die "pacman falló. Puedes volver atrás con: ribbit rollback"

    if [[ -z $from ]]; then
        if command -v paru >/dev/null; then
            if ((RIBBIT_PROGRESO)); then
                ribbit_aviso "Los paquetes de AUR se actualizan desde la terminal con: ribbit update"
            else
                ribbit_as_user paru -Sua --noconfirm || ribbit_say warn "paru no pudo actualizar los paquetes de AUR."
            fi
        fi
        if command -v flatpak >/dev/null; then
            ribbit_paso flatpak "Actualizando Flatpak…"
            ribbit_run flatpak update -y --noninteractive || ribbit_aviso "Flatpak no pudo actualizar."
        fi
        if command -v fwupdmgr >/dev/null; then
            ribbit_paso firmware "Consultando el firmware…"
            fwupdmgr refresh >/dev/null 2>&1
            ribbit_run fwupdmgr get-updates
            case $? in 0 | 2) ;; *) ribbit_aviso "No se pudo consultar el firmware (fwupd)." ;; esac
        fi
    fi

    if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
        local errores
        errores=$(ribbit_as_user hyprctl configerrors 2>&1)
        if [[ -n $errores && $errores != *"no errors"* ]]; then
            ribbit_aviso "La configuración de Hyprland tiene errores tras actualizar:"
            if ((RIBBIT_PROGRESO)); then
                while IFS= read -r linea; do ribbit_tsv log "$linea"; done <<<"$errores"
            else
                printf '%s\n' "$errores" >&2
            fi
        fi
    elif ! ((RIBBIT_PROGRESO)); then
        ribbit_say info "Sin sesión de Hyprland: no se revisa su configuración."
    fi
    if ((RIBBIT_PROGRESO)); then
        ribbit_paso fin "Sistema actualizado."
        ribbit_tsv fin ok "Sistema actualizado."
    else
        ribbit_say ok "Sistema actualizado."
    fi
}
