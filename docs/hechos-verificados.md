# Hechos verificados (Task 1)

Comprobados el 2026-12-02 en Arch Linux (WSL2) con `[core] [extra] [multilib]` y `[cachyos]` (genérico, al final).
Las tareas siguientes usan estos valores en lugar de suponerlos. `scripts/check-pkgs.sh` repite la comprobación de nombres.

## Nombres de paquetes (§10 del diseño)

`check-pkgs.sh --build` → **81/81 OK** tras un cambio de nombre (ver abajo).

| Paquete | Dónde está | Versión | Nota |
|---|---|---|---|
| `linux-cachyos` / `-headers` / `-nvidia-open` | `[cachyos]` | 7.3.5-2 | Mismo número de compilación en kernel y módulo |
| `linux-cachyos-lts` / `-headers` / `-nvidia-open` | `[cachyos]` | 6.18.64-1 | Existe: no hace falta el respaldo `linux-lts` + `nvidia-open-lts` (que también existe en `[extra]`) |
| `proton-cachyos` | **no existe** | — | **Sustituido por `proton-cachyos-slr`** (`[cachyos]`, 1:11.0.20261015-1, compilado para el Steam Linux Runtime). También existe `proton-cachyos-native` |
| `cachyos-settings`, `cachyos-ananicy-rules` | `[cachyos]` | 1:1.4.6-1, 1:1.1.50-1 | |
| `scx-scheds`, `scx-tools` | `[extra]` | 1.1.5-1, 1.2.0-2 | Ya no vienen de CachyOS |
| `ananicy-cpp` | `[extra]` | 1.2.0-1 | No se vendoriza |
| `python-vdf` | `[extra]` | 4.0-5 | No se vendoriza |
| `asusctl`, `rog-control-center` | `[extra]` | 6.5.0-1 | **Ya están en Arch**: no se vendorizan |
| `steam-devices` | `[multilib]` | 1.0.0.87-3 | |
| `grub-btrfs` | `[extra]` | 4.14-1 | Trae el hook `grub-btrfs-overlayfs` y `grub-btrfsd.service` |
| `supergfxctl`, `calamares`, `proton-ge-custom-bin`, `papirus-folders`, `bibata-cursor-theme-bin`, `tokyonight-gtk-theme-git` | solo AUR | 5.2.7-2, 3.4.2-2, 1:GE_Proton11_16-2, 1.14.0-1, 2.0.7-1, r70.2f566d89-2 | Se vendorizan en Task 2b |
| `heroic-games-launcher-bin`, `paru` | AUR **y** `[cachyos]` | 2.22.1-2, 2.2.1-1 | Ver "Decisión pendiente" |

## Firmware MediaTek
`linux-firmware` ya es un metapaquete: depende de `linux-firmware-mediatek` (paquete separado en `[core]`, 20261124-1),
`-amdgpu`, `-nvidia`, etc. Instalar `linux-firmware` basta; se nombra `linux-firmware-mediatek` en `packages.x86_64`
solo por claridad. (`[cachyos]` también trae `linux-firmware*`, pero queda por debajo de `[core]`.)

## `scx_loader`
- Binario y servicio en `scx-tools`: `/usr/bin/scx_loader`, `/usr/bin/scxctl`, `scx_loader.service`.
- Configuración por defecto: `/usr/share/scx_loader/config.toml`. El binario busca además `/etc/scx_loader/config.toml`
  y `/etc/scx_loader.toml`. **RanitaxOS escribe `/etc/scx_loader/config.toml`** (en `ranitax-settings`) con
  `default_sched = "scx_lavd"` y `default_mode = "Gaming"`.
- `scx-scheds` trae además `scx.service` (el método antiguo); no se activa.

## Hyprland: validar la configuración sin arrancarlo
`Hyprland --verify-config` ("Do not run Hyprland, only print if the config has any errors"), con `--config FILE` para
elegir el archivo. Es lo que usa `tests/config/validate.sh`.

## `ntsync`
El kernel `linux-cachyos` trae `ntsync.ko.zst` como módulo: se carga con `/etc/modules-load.d/ntsync.conf`.

## `asusctl` (6.5.0): límite de batería
`asusctl battery limit <20-100>` → la distro usa `asusctl battery limit 80`. Consulta: `asusctl battery info`.
Carga completa puntual: `asusctl battery oneshot`.
Si `asusctl` no ve el portátil, el respaldo de §10 sigue valiendo: `/sys/class/power_supply/BAT*/charge_control_end_threshold`.

## Heroic y Lutris: "usar gráfica dedicada"
Leído en el código fuente de las versiones empaquetadas (Heroic v2.22.1, Lutris 0.5.23).

**Heroic** (`src/backend/config.ts`, `src/backend/launcher.ts`, `src/backend/constants/paths.ts`):
- Archivo: `~/.config/heroic/config.json`; clave global `defaultSettings.nvidiaPrime` (booleano, por defecto `false`).
  Con `true` pone `DRI_PRIME=1`, `__NV_PRIME_RENDER_OFFLOAD=1` y `__GLX_VENDOR_LIBRARY_NAME=nvidia` al lanzar.
- Heroic mezcla el archivo con sus valores de fábrica, así que basta un archivo parcial. **Pero** recalcula `winePrefix`
  desde el archivo: si falta, queda indefinido. El `/etc/skel/.config/heroic/config.json` debe llevar como mínimo:
  ```json
  { "defaultSettings": { "nvidiaPrime": true, "winePrefix": "~/Games/Heroic/Prefixes/shared" } }
  ```
  (`~/Games/Heroic/Prefixes/shared` es el valor de fábrica.)

**Lutris** (`lutris/sysoptions.py`, `lutris/runners/runner.py`, `lutris/config.py`):
- **No existe** una opción booleana "Use discrete graphics". Lo que hay es la opción del sistema `gpu`, una lista cuyo
  valor es el nombre de la tarjeta (`card0`, `card1`…), y ese número no es estable entre arranques ni entre equipos.
- **Cambio respecto al diseño**: se usa la opción `prefix_command` ("Command prefix"), que antepone un comando a cada juego.
  `/etc/skel/.config/lutris/system.yml`:
  ```yaml
  system:
    prefix_command: prime-run
  ```
  Lutris aplica sus valores por defecto y encima los de `system.yml`, así que basta esa clave.
- **Ojo (sin verificar en hardware)**: `prime-run` exporta `__GLX_VENDOR_LIBRARY_NAME=nvidia`; en un equipo sin NVIDIA
  (la VM, PCs solo AMD/Intel) eso puede romper los juegos OpenGL. Lo mismo vale para el `prime-run` que `ribbit steam dgpu`
  antepone en Steam. Propuesta para Task 5/7: un envoltorio propio (p. ej. `ranitax-dgpu-run`) que use `prime-run` solo si
  existe `/dev/dri/ranitax-dgpu` y, si no, ejecute el juego tal cual (encaja con el punto 1 de "Review Focus").

## Decisión pendiente para el revisor
`heroic-games-launcher-bin` y `paru` existen en `[cachyos]`. El plan (Task 2b) dice que lo que esté en `[cachyos]` no se
vendoriza, pero el diseño (§3.2) limita `[cachyos]` a kernels, NVIDIA, `proton-cachyos`, `scx-*`, `cachyos-settings`
y `cachyos-ananicy-rules`. Se aplica el diseño: **Heroic y paru se vendorizan desde AUR** (coste: `paru` compila Rust
en cada build). Cambiarlo es quitar dos carpetas de `pkgs/aur/`. Lo mismo para `bibata-cursor-theme` (en `[cachyos]`
con ese nombre; se usa el `-bin` de AUR).

## Decisiones del revisor (2026-12-02)
1. **`ranitax-dgpu-run`** (aprobado): envoltorio que ejecuta `prime-run "$@"` solo si hay una NVIDIA utilizable y, si no,
   `exec "$@"` sin tocar variables. Comprobación: existe `/dev/dri/ranitax-dgpu` **y** el módulo está cargado
   (`/proc/driver/nvidia/version`). No se usa `nvidia-smi` para esto: despierta la RTX y anula RTD3.
   Lo usan Lutris (`prefix_command: ranitax-dgpu-run`), `ribbit steam dgpu` (`ranitax-dgpu-run %command%`, nativos y Proton)
   y Heroic si hiciera falta. Va en `ranitax-settings` (Task 3) o en `ribbit` (Task 5).
2. **Heroic, paru y Bibata** desde AUR (se mantiene el diseño). `paru` no se recompila en cada build: `build-repo.sh`
   reutiliza el paquete ya construido si no cambió su PKGBUILD (`.built-state`).
3. **`proton-cachyos-slr`** queda como Proton de CachyOS por defecto.

## Task 3 (2026-12-03)
- **snapper** lee las plantillas de `/usr/share/snapper/config-templates/` (el paquete trae `default` ahí): la de RanitaxOS
  va en `/usr/share/snapper/config-templates/ranitax` (el plan decía `/etc/snapper/config-templates/`).
  Se usa con `snapper -c root create-config -t ranitax /` (Task 10).
- **cachyos-settings** ya trae `/usr/lib/systemd/zram-generator.conf` (`zram-size = ram`), `/usr/lib/modules-load.d/ntsync.conf`,
  reglas udev de RTD3 para NVIDIA y `options nvidia NVreg_InitializeSystemMemoryAllocations=0`. `ranitax-settings`
  reemplaza el de zram desde `/etc` (mitad de la RAM) y vuelve a poner `NVreg_InitializeSystemMemoryAllocations=1`
  (el 0 no borra la memoria entregada a la GPU; pendiente de confirmar con el revisor).
- **ufw** dentro de un chroot: `ufw default …` y `ufw allow <perfil>` funcionan (iptables avisa, pero sale 0);
  `ufw enable` no, por eso `ufw-defaults` deja `ENABLED=yes` en `/etc/ufw/ufw.conf` y lo aplica `ufw.service`.
- El preset (`80-ranitax.preset`) solo actúa con `systemctl preset-all` o en el primer arranque: lo ejecutan la ISO (Task 9)
  y el instalador (Task 10).

## Task 7 (2026-12-03): escritorio
- **Hyprland 0.57.2 se configura solo en Lua**: `~/.config/hypr/hyprland.lua` (el formato hyprlang de `hyprland.conf` ya
  no se acepta: hasta `general { }` falla como Lua). API: `hl.config({...})`, `hl.bind("SUPER + X", hl.dsp.…, {opciones})`,
  `hl.on("hyprland.start", function() hl.exec_cmd(…) end)` (en lugar de `exec-once`), `hl.layer_rule({match = {namespace = …}, blur = true})`,
  `hl.curve`/`hl.animation`. Referencia: `/usr/share/hypr/hyprland.lua` y `/usr/share/hypr/stubs/hl.meta.lua`.
  Desde `hyprctl`: `hyprctl dispatch 'hl.dsp.exit()'`. `Hyprland --verify-config --config <archivo>` sigue funcionando
  y detecta claves y funciones inexistentes (probado).
- Hyprland trae **`start-hyprland`** (lanzador recomendado, vigila a Hyprland): `ranitax-hypr-launch` lo usa si existe.
- hyprlock 0.9.7, hypridle 0.1.8 y hyprpaper 0.8.5 siguen con hyprlang. hyprpaper 0.8 usa bloques
  `wallpaper { monitor = …  path = …  fit_mode = cover }` (ya no `preload`).
- **LibreWolf 161** (`EnterprisePoliciesParent.sys.mjs`): si existe `<SysConfD>/policies/policies.json` lo usa **en lugar**
  del `distribution/policies.json` del paquete (no los mezcla). Escribir uno en `/etc` quitaría las políticas de privacidad
  de LibreWolf, así que no se escribe. Su tema por defecto ("automático") sigue el tema GTK (Tokyonight-Dark).
  `.desktop`: `librewolf.desktop`.
- Tema GTK del paquete `tokyonight-gtk-theme-git`: `Tokyonight-Dark`.
- **Sin verificar** (se probará en la VM, Task 11): `hl.dsp.dpms({ action = "off" })` (deducido de la API de `float`),
  el tema Kvantum solo con colores (sin SVG propio), y que asusctl/supergfxctl funcionen desde la barra sin root.
