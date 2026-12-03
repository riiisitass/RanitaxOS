# RanitaxOS 🐸

Distro Linux basada en Arch para el uso diario y el gaming, con identidad de rana.

- Diseño: `docs/superpowers/specs/2026-12-02-ranitaxos-design.md`
- Plan de la fase 1: `docs/superpowers/plans/2026-12-02-ranitaxos-fase1.md`

## Construir

1. Instalar WSL con Arch (una vez, en PowerShell como administrador): `scripts\setup-wsl.ps1`
2. Preparar el entorno (dentro de WSL): `bash scripts/wsl-bootstrap.sh`
3. Construir: `./build.sh` (release) o `./build.sh --test` (ISO de pruebas para la VM)
