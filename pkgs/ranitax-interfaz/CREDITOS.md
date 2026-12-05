# Créditos

La interfaz de RanitaxOS es una copia adaptada de **Quantum Shell**, de Quantum Linux:
https://github.com/QuantumLinux-arch/quantum-linux (commit `e59154a3ad7312e161f9cdf11aacc9622506998d`, 2026-11-08).

- `files/ranitax/` viene de `packages/quantum-shell/files/quantum/`.
- `tema/ranitax-tema` viene de `packages/quantum-desktop/files/bin/quantum-theme`.
- `tema/settings.json` y `tema/palette.json` vienen de `packages/quantum-desktop/files/`.

Ideas adaptadas de **Quantum Linux 2.0** (ISO `quantumlinux-2.0-2026.11.13`, GPL-3.0-or-later), reescritas para Hyprland
y sin su marca: aviso de batería baja (`modules/BatteryWatch.qml`), monitores que se recuerdan (`modules/OutputsWatch.qml`
y `bin/ranitax-monitores`), luz del teclado (`services/KbdLight.qml`), Modos (`services/Modes.qml`, `ModesPage.qml`),
Perfiles (`services/Profiles.qml`, `ProfilePage.qml`, `bin/ranitax-perfil`), widgets del escritorio
(`modules/desktop/DesktopWidget.qml`), Novedades (`modules/whatsnew/WhatsNew.qml`), Menú Inicio (`LauncherPage.qml`),
Pasar desde Windows (`MigratePage.qml`, `bin/ranitax-migrar`, que lee la partición de Windows en vez de un pendrive) y
el paso «Tus apps» del instalador (`ranitax-installer`: `tus-apps.qml` y el job `ranitaxapps`; `bin/ranitax-apps-pendientes`).

Licencia: GPL-3.0-or-later (archivo `LICENSE`), igual que el original. Los cambios de RanitaxOS están en el
historial de git de este repositorio; el primer commit de esta carpeta es la copia sin cambios.

La fuente de íconos Material Symbols Rounded es de Google, con licencia Apache-2.0; se descarga al compilar.

"Quantum Linux" y sus logos son de sus autores. RanitaxOS no los usa como marca propia.
