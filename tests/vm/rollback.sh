#!/usr/bin/env bash
# RanitaxOS: prueba de vuelta atrás de §3.4 (criterio 6), por pasos.
# Uso (en el invitado, sistema instalado desde una ISO -test):
#   bash rollback.sh prepare   instala ranitax-break desde [ranitax-testing] (snap-pac guarda la instantánea "pre")
#   (reiniciar: la sesión RanitaxOS ya no arranca; en GRUB elegir "RanitaxOS snapshots" -> la "pre" de ranitax-break;
#    iniciar sesión, ejecutar "ribbit rollback" y reiniciar)
#   bash rollback.sh verify    comprueba que ranitax-break ya no está y que la sesión gráfica arrancó
set -uo pipefail

case ${1:-} in
prepare)
    grep -q '^\[ranitax-testing\]' /etc/pacman.conf || { echo "FAIL falta [ranitax-testing] (¿ISO -test?)"; exit 1; }
    sudo pacman -Sy --noconfirm ranitax-break || { echo "FAIL no se pudo instalar ranitax-break"; exit 1; }
    pre=$(sudo snapper -c root list --columns number,type,description | grep -i 'pre' | tail -1)
    echo "Instantánea antes de ranitax-break: ${pre:-ninguna}"
    [[ -n $pre ]] || { echo "FAIL snap-pac no creó la instantánea pre"; exit 1; }
    echo "PASS prepare: reinicia; la sesión RanitaxOS no debería arrancar."
    ;;
verify)
    ok=1
    if pacman -Q ranitax-break >/dev/null 2>&1; then echo "FAIL ranitax-break sigue instalado"; ok=0; fi
    if [[ -e /etc/sddm.conf.d/99-break.conf ]]; then echo "FAIL sigue 99-break.conf"; ok=0; fi
    if pgrep -x Hyprland >/dev/null || pgrep -x Hyprland-wrapped >/dev/null; then
        echo "OK Hyprland en marcha"
    else
        echo "FAIL la sesión gráfica no arrancó (Hyprland no está en marcha)"; ok=0
    fi
    ((ok)) && echo "PASS verify" || exit 1
    ;;
*)
    echo "Uso: rollback.sh prepare|verify" >&2; exit 2 ;;
esac
