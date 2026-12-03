# Paquetes de AUR vendorizados

Cada carpeta es una copia del repositorio de AUR en el commit indicado, **leída entera** antes de copiarla
(PKGBUILD, `.install`, parches y archivos auxiliares). Fuentes y sumas comprobadas con `makepkg --verifysource`.
Revisión: 2026-12-02. Para actualizar un paquete: volver a clonar, leer el diff contra esta copia, copiar y anotar aquí.

Uso: **R** = runtime del sistema instalado, **I** = solo instalador/ISO, **M** = mantenimiento.

## supergfxctl
- AUR `076da26a50354f6a64763f152cc4e6523bc5181d` (2025-06-18), versión 5.2.7-2. Uso: R (hardware).
- Sigue haciendo falta aunque `asusctl` esté en `[extra]`: `asusctl` no cambia el modo de GPU (Híbrido/Integrado).
- Compila Rust (`makedepends=rust`). Fuente: tarball de GitLab, sha512.

## calamares
- AUR `167151beb537c06cb75c8dbfd409799ba308bb66` (2026-03-23), versión 3.4.2-2. Uso: I (solo la ISO).
- **No se copian** `0001-support-paru.patch` ni `0001-support-yay.patch`: el PKGBUILD no los aplica y crean
  `/etc/sudoers.d/autoupdate` con `NOPASSWD` (prohibido por el diseño).
- Dependencias Qt6/KF6 (`kpmcore`, `kcoreaddons`, `qt6-declarative`, `qt6-svg`, `yaml-cpp`) desde `[extra]`.
- **Cambio local** (`pkgrel=2.1`): se añaden `python` (sus módulos `main.py` y `libpython3.14` los usan) y
  `hicolor-icon-theme` a `depends`; namcap los marcaba como errores (`E:`) en el PKGBUILD de AUR.
- **Parche local** `ranitax-particiones.patch` (`pkgrel=2.2`, Task 10), en `ChoicePage.cpp`: Calamares 3.4.2 no tiene
  opción para lo que exige §3.9, así que (1) la opción "Instalar junto a" (redimensiona NTFS) se oculta siempre;
  (2) si os-prober encuentra Windows en el disco se oculta "Borrar disco"; y (3) en ese disco "Reemplazar" solo
  acepta el espacio libre (nunca una partición existente). Al actualizar Calamares hay que rehacerlo.
- Nunca debe quedar en el sistema instalado (lo quita el propio instalador, Task 10).

## proton-ge-custom-bin
- AUR `59d03b2bd14ad09b38a741a908d22b7a0c4c489e` (2026-12-02), versión 1:GE_Proton11_16-2. Uso: R (juegos).
- Reempaqueta el tarball oficial de GitHub (sha512). Instala `/etc/security/limits.d/10-games.conf`
  (`@games - nice -11`) y el lanzador `/usr/bin/proton-ge`.
- **Cambio local** (`pkgrel=2.1`): `user_settings.py` se instala 0644 root:root. En AUR era 0775 del grupo
  `games`, y Proton ejecuta ese Python en las partidas de cualquier usuario: un miembro de `games` podía inyectar
  código en la sesión de otro. Los ajustes por juego se hacen con variables de entorno en Steam.
- `namcap-ignore` (aceptado): librerías que pone el runtime de Steam ("Dependency … not included"), binarios en
  `compatibilitytools.d` ("ELF file outside of a valid path"), licencias sin formato SPDX, y RUNPATH
  `/files/lib/x86_64-linux-gnu` en `pgrep`/`pkill` de protonfixes (ruta en la raíz que solo root puede crear).
- Depende de `ntsync-autoload` (`[extra]`, instala `/usr/lib/modules-load.d/10-ntsync.conf`), que ya carga
  `ntsync`: Task 3 no debe instalar otro archivo con ese nombre.
- `ntsync-autoload` depende del virtual `NTSYNC-MODULE`, que proveen `linux`, `linux-lts`, `linux-cachyos` y
  `linux-cachyos-lts`. En el chroot de construcción pacman elige `linux` (inofensivo); en la ISO y el sistema
  instalado (Task 9/10) los kernels CachyOS deben instalarse en la misma transacción para que no entre `linux`.

## papirus-folders
- AUR `db13c53003228bc2f7a5aa514bfecfb1a9d0541f` (2026-10-03), versión 1.14.0-1. Uso: R (tema).
- Fuente: tag git **firmado** (`validpgpkeys` 1BA35B1B…E78EC, llave en `keys/pgp/`). Trae un hook de pacman que
  reaplica el color de carpetas al actualizar `papirus-icon-theme`.

## bibata-cursor-theme-bin
- AUR `5d418e2c328f988b0b5c4fc51e6ca9619bfda293` (2025-08-02), versión 2.0.7-1. Uso: R (tema).
- Tarball oficial de GitHub (sha256). `[cachyos]` tiene `bibata-cursor-theme`, pero queda fuera de su alcance (§3.2).

## tokyonight-gtk-theme-git
- AUR `a5802632a81927e9129cba9a508ca2c2960f09a5` (2024-07-04). Uso: R (tema).
- **Cambio local**: la fuente se fija a `#commit=6c340e058e84c1975a038a8e5d1e384477225dc0` (r96, el último del
  proyecto el 2026-12-02; el AUR apuntaba a la rama sin fijar). `pkgver=r96.6c340e05`, `pkgrel=2`.
  Licencia corregida a `GPL-3.0-only` (SPDX; el LICENSE es la GPL v3 y el proyecto no dice "o posterior").
  Revisado `themes/install.sh` en ese commit: con `--dest` solo instala en el destino; no toca `~/.config`
  salvo con `--libadwaita`, que el PKGBUILD no usa.

## heroic-games-launcher-bin
- AUR `023df02bf8f8621ebb64de895062b934e2e8304f` (2026-10-15), versión 2.22.4-1. Uso: R (juegos).
- Reempaqueta el `.pacman` oficial de GitHub (sha256).
- `namcap-ignore`: se acepta "ELF files outside of a valid path ('opt/')": es una app Electron autocontenida en
  `/opt/Heroic`, como permite la política de Arch para software empaquetado entero.
- `[cachyos]` lo tiene (2.22.1), pero queda fuera de su alcance (§3.2).
- La clave `defaultSettings.nvidiaPrime` sigue igual en 2.22.4 (`src/backend/config.ts` y `launcher.ts`, comprobado).

## paru
- AUR `f8bb12fcd306aef6a6a8f8790d63e729a76849c9` (2026-11-18), versión 2.2.1-1. Uso: M.
- Compila Rust (`cargo`); `build-repo.sh` no lo recompila si no cambia (`out/.built-state`).

## Avisos de namcap
Build del 2026-12-03 (`out/namcap.log`). Ningún aviso pide cambios; los errores aceptados están en cada `namcap-ignore`.
- **Todos**: "Dependency … detected and implicitly satisfied" (glibc, libgcc…) e "included, but may not be needed": normales.
- **calamares**: librerías y módulos Python/QML propios (`libcalamares*`). `toml` lo importa solo el modo greetd de
  `displaymanager/main.py`; con SDDM no hace falta `python-toml`.
- **heroic-games-launcher-bin**: binarios de Electron en `/opt` y librerías sin usar (`libpthread`, `libdl`).
- **proton-ge-custom-bin**: ~1100 avisos de binarios y carpetas de Wine dentro de `compatibilitytools.d` y
  librerías que pone el runtime de Steam.
- **papirus-folders**, **paru**: solo dependencias implícitas.
- **bibata-cursor-theme-bin**, **supergfxctl**, **tokyonight-gtk-theme-git**: sin avisos relevantes.

## quickshell
- **No es de AUR**: PKGBUILD oficial de Arch (`[extra]`), commit `341378af3c7a59abd642842b61a2831f89220ae9`
  (2026-10-08), versión 0.3.2-1. Uso: R (la interfaz Charca). El repositorio de Arch no trae otros archivos que usar.
- **Por qué se recompila** (`pkgrel=1.1`): el de `[extra]` se compiló con Qt 6.12.0 y el sistema ya trae
  Qt 6.12.1; Quickshell usa APIs privadas de Qt y avisa "This is likely to cause crashes" (visto en la VM,
  Task 11). Recompilado en el chroot limpio queda enlazado a las Qt actuales.
- Único cambio además del `pkgrel`: `DISTRIBUTOR` (sale en `qs --version` y en los informes de fallos).
- Cuando Arch publique `0.3.2-2` o una versión nueva, la suya gana (2 > 1.1) y esta carpeta se puede borrar.
  Si las Qt vuelven a avanzar sin que Arch recompile, subir `pkgrel` (1.2…) y volver a construir.

## whitesur-icon-theme
- AUR `96a14475f7e05f7e0315b416c7faf03b5f2b5c60` (2026-09-10), versión 2026.09.10-1. Uso: R (escritorio).
- Íconos estilo macOS que pidió el autor (2026-12-03) en lugar de Papirus. Fuente: tarball de GitHub, sha256 comprobada.
- Se leyó el `install.sh` de upstream que ejecuta el PKGBUILD: solo copia archivos, crea enlaces y regenera la caché.
- **Cambio local** (`pkgrel=1.1`): instala también la variante verde (`-t default green`); el sistema usa
  `WhiteSur-green-dark`. Papirus se queda instalado como respaldo.
- **Cambio local** (`pkgrel=1.2`): borra los enlaces rotos de verdad (`find -xtype l`, en bucle). namcap además
  marca como rotos enlaces que pasan por enlaces a carpetas (p. ej. `WhiteSur-dark/status/22 → ../../WhiteSur/status/22`),
  que sí funcionan: excepción en `namcap-ignore`, limitada a enlaces dentro de `usr/share/icons/WhiteSur*`.
